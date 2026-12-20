#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct LiveView: View {
    let player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @State private var stationEditorTarget: StationEditorTarget?
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            SegmentedControl(
                selection: Binding<LiveSegment>(get: { follows.liveTab.segment }, set: { segment in
                    _ = Task<Void, Never> { await follows.selectLiveSegment(segment) }
                }),
                segments: follows.liveTab.segments.map { ($0, segmentTitle($0)) }
            )
            .padding(.horizontal)
            List {
                switch follows.liveTab.segment {
                case .myStations:
                    StationsSection(player: player, trackInfo: trackInfo, editorTarget: $stationEditorTarget)
                    followedSections
                case .music:
                    LiveCatalogSections(view: follows.liveTab.music, player: player)
                case .podcasts:
                    LiveCatalogSections(view: follows.liveTab.podcasts, player: player)
                }
            }
        }
        .libraryRowActions(player: player)
        .stationEditorSheet(
            target: $stationEditorTarget, player: player, trackInfo: trackInfo, undoCenter: undoCenter
        )
        .task {
            await follows.openLive()
            for await view in await follows.liveRunner.views {
                guard !Task.isCancelled else { break }
                follows.receiveLive(view)
                player.updateLiveItemStatus(view.liveNow + view.music.liveNow + view.podcasts.liveNow)
            }
        }
        .task(id: StationsModel.shared.view.feedGuids) { await follows.refreshLiveStations() }
        .task(id: follows.list) { await follows.refreshLiveFollows() }
        .task(id: SavedCatalogFilter.shared.filter) { await follows.refreshLiveFollows() }
        .onDisappear { Task { await follows.liveRunner.send(.closed) } }
        .onChange(of: scenePhase, initial: true) { oldPhase, newPhase in
            follows.liveSceneIsActive = newPhase == .active
            Task {
                if newPhase == .active {
                    await follows.liveRunner.send(.appResumed(nowMs: SearchListRunner.nowMs(),
                                                              unixSecs: Int64(Date().timeIntervalSince1970)))
                } else if oldPhase == .active { await follows.liveRunner.send(.appPaused) }
            }
        }
    }

    private func segmentTitle(_ segment: LiveSegment) -> String {
        switch segment {
        case .myStations: "My Stations"
        case .music: "Music"
        case .podcasts: "Podcasts"
        }
    }

    @ViewBuilder
    private var followedSections: some View {
        if let line = FilterStateText.line(follows.liveTab.filter) {
            Text(line).foregroundStyle(.secondary)
        }
        if LiveTab.needsFollow(follows.list) {
            Text("Follow an artist in Search to see their live items here.")
        } else {
            if case .failed(let text) = follows.liveTab.state {
                Text(text).foregroundStyle(.secondary)
            }
            LiveItemsSection(title: "Live now", rows: follows.liveTab.liveNow, player: player)
            LiveItemsSection(title: "Starting soon", rows: follows.liveTab.startingSoon, player: player)
            LiveItemsSection(title: "Recently live", rows: follows.liveTab.recentlyLive, player: player)
            NewArtistReleases(rows: follows.liveTab.newReleases)
        }
    }
}

@MainActor
private struct LiveCatalogSections: View {
    let view: LiveSegmentView
    let player: RadioPlayer

    var body: some View {
        if let line = FilterStateText.line(view.filter) {
            Text(line).foregroundStyle(.secondary)
        }
        if case .failed(let text) = view.state {
            Text(text).foregroundStyle(.secondary)
        }
        // musicindex ADR 0140 R-LIVETAB-1 item 4: after a 404 of the group podcast, the note replaces the rows.
        if let note = view.note {
            Text(note).foregroundStyle(.secondary)
        } else {
            LiveItemsSection(title: "Live now", rows: view.liveNow, player: player, showsAdd: true)
            LiveItemsSection(title: "Starting soon", rows: view.startingSoon, player: player, showsAdd: true)
            if view.liveNow.isEmpty && view.startingSoon.isEmpty && showsEmpty {
                Text("Nothing is live or starting soon.").foregroundStyle(.secondary)
            }
        }
    }

    private var showsEmpty: Bool {
        switch view.state {
        case .idle, .failed: true
        case .loading, .paused: false
        }
    }
}

@MainActor
struct LiveItemsSection: View {
    let title: LocalizedStringKey
    let rows: [LiveTabRow]
    let player: RadioPlayer
    var showsAdd = false

    var body: some View {
        if !rows.isEmpty {
            Section(title) {
                ForEach(rows) { row in
                    if showsAdd {
                        LiveStationAddRow(row: row, player: player)
                    } else {
                        LiveItemPlaybackRow(row: row, player: player)
                    }
                }
            }
        }
    }
}

@MainActor
private struct LiveStationAddRow: View {
    let row: LiveTabRow
    let player: RadioPlayer
    @State private var error: String?
    @State private var adding = false

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                LiveItemPlaybackRow(row: row, player: player)
                Button(action: add) {
                    if row.added { Text("Added") } else { Text("Add") }
                }
                .buttonStyle(.borderless)
                .disabled(row.added || adding)
            }
            if let error {
                Text(error).foregroundStyle(Color.danger)
            }
        }
    }

    private func add() {
        guard !adding else { return }
        adding = true
        error = nil
        Task {
            defer { adding = false }
            let result = await StationsModel.shared.send(.addFeed(
                id: UUID().uuidString, feedGuid: row.feedGuid, group: row.group,
                liveItemGuid: row.id, title: row.title, imageUrl: row.imageUrl
            ))
            if let failure = result?.error {
                error = stationErrorText(error: failure, appName: "Rainbrook")
            }
        }
    }
}

@MainActor
struct LiveItemPlaybackRow: View {
    let row: LiveTabRow
    let player: RadioPlayer

    var body: some View {
        if row.canPlay {
            Button { player.playLiveItem(row) } label: {
                LiveItemLabel(row: row)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Play")
        } else {
            LiveItemLabel(row: row)
        }
    }
}

struct LiveItemLabel: View {
    let row: LiveTabRow

    var body: some View {
        HStack(spacing: 12) {
            BrowserArtwork(cover: Cover(row.imageURL, source: .index), color: ColorTokens.feed)
            VStack(alignment: .leading, spacing: 4) {
                Text(row.title).foregroundStyle(.primary)
                if let feedTitle = row.feedTitle {
                    Text(feedTitle).font(.subheadline).foregroundStyle(.secondary)
                }
                if row.showsLiveDot {
                    LiveDot().font(.caption)
                } else if row.section == .startingSoon, let start = row.scheduledStart {
                    // musicindex ADR 0085 R-DATE-1: uses the system language for the date.
                    Text(Date(timeIntervalSince1970: Double(start)),
                         format: .dateTime.day().month(.abbreviated).year().hour().minute())
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            if row.canPlay {
                Image(systemName: "play.fill")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: ItemRow.height)
        .contentShape(Rectangle())
    }
}

private struct NewArtistReleases: View {
    let rows: [RecentFeedRow]

    var body: some View {
        if !rows.isEmpty {
            Section("New from your artists") {
                ForEach(rows) { row in
                    let route = BrowserRoute.release(feedGuid: row.id, title: row.title)
                    NavigationLink(value: route) {
                        ReleaseRowLabel(route: route, title: row.title, subtitle: row.subtitle ?? "", cover: Cover(row.imageURL, source: .index),
                                        subtitleIsMuted: row.subtitleIsFallback,
                                        addTarget: .releaseFeed(feedGuid: row.id, group: .music))
                    }
                    .libraryRowFailure(anchorID: row.id)
                }
            }
        }
    }
}
#endif
