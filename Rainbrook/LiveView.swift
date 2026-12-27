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
                    _ = Task<Void, Never> { await follows.live.select(segment) }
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
            .earlyCoverList(earlyRows)
        }
        .libraryRowActions(player: player)
        .stationEditorSheet(
            target: $stationEditorTarget, player: player, trackInfo: trackInfo, undoCenter: undoCenter
        )
        .task(id: follows.indexBase) {
            await follows.runLive { view in
                player.updateLiveItemStatus(view.liveNow + view.music.liveNow + view.podcasts.liveNow)
            }
        }
        .task(id: StationsModel.shared.view.feedGuids) { await follows.refreshLiveStations() }
        .task(id: follows.list) { await follows.readFollowedFeeds() }
        .task(id: SavedCatalogFilter.shared.filter) { await follows.readFollowedFeeds() }
        .onDisappear { Task { await follows.liveRunner.send(.closed) } }
        .onChange(of: scenePhase, initial: true) { oldPhase, newPhase in
            Task {
                if newPhase == .active {
                    await follows.liveRunner.send(.appResumed(nowMs: SearchListRunner.nowMs(),
                                                              unixSecs: Int64(Date().timeIntervalSince1970)))
                } else if oldPhase == .active { await follows.liveRunner.send(.appPaused) }
            }
        }
    }

    private var earlyRows: [EarlyCoverRow] {
        let live = follows.liveTab
        switch live.segment {
        case .myStations:
            let stations = EarlyCoverRow.rows(StationsModel.shared.view.rows, id: \.id, section: "stations") {
                $0.kind == .typed ? nil : Cover($0.imageUrl, source: .index)
            }
            guard !LiveTab.needsFollow(follows.list) else { return stations }
            return stations + LiveItemsSection.earlyRows(live.liveNow, section: "live")
                + LiveItemsSection.earlyRows(live.startingSoon, section: "soon")
                + LiveItemsSection.earlyRows(live.recentlyLive, section: "recent")
        case .music, .podcasts:
            let catalog = live.segment == .music ? live.music : live.podcasts
            guard catalog.note == nil else { return [] }
            return LiveItemsSection.earlyRows(catalog.liveNow, section: "live")
                + LiveItemsSection.earlyRows(catalog.startingSoon, section: "soon")
        }
    }

    private func segmentTitle(_ segment: LiveSegment) -> String {
        switch segment {
        case .myStations: appText("My Stations")
        case .music: appText("Music")
        case .podcasts: appText("Podcasts")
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
            LiveItemsSection(title: appText("Live now"), rows: follows.liveTab.liveNow, player: player)
            LiveItemsSection(title: appText("Starting soon"), rows: follows.liveTab.startingSoon, player: player, earlySection: "soon")
            LiveItemsSection(title: appText("Recently live"), rows: follows.liveTab.recentlyLive, player: player, earlySection: "recent")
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
            LiveItemsSection(title: appText("Live now"), rows: view.liveNow, player: player, showsAdd: true)
            LiveItemsSection(title: appText("Starting soon"), rows: view.startingSoon, player: player, showsAdd: true, earlySection: "soon")
            if LiveTabModel.showsEmptyText(view) {
                Text("Nothing is live or starting soon.").foregroundStyle(.secondary)
            }
        }
    }
}

@MainActor
struct LiveItemsSection: View {
    let title: String
    let rows: [LiveTabRow]
    let player: RadioPlayer
    var showsAdd = false
    var earlySection = "live"

    static func earlyRows(_ rows: [LiveTabRow], section: String) -> [EarlyCoverRow] {
        EarlyCoverRow.rows(rows, id: \.id, section: section) { Cover($0.imageUrl, source: .index) }
    }

    var body: some View {
        if !rows.isEmpty {
            Section(title) {
                ForEach(rows) { row in
                    Group {
                        if showsAdd {
                            LiveStationAddRow(row: row, player: player)
                        } else {
                            LiveItemPlaybackRow(row: row, player: player)
                        }
                    }
                    .earlyCoverRow(row.id, section: earlySection)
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading) {
            // At an accessibility text size, the controls are below the text. Else they break its words.
            let layout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
            layout {
                LiveItemPlaybackRow(row: row, player: player)
                // The bell target and the padding of Add give the space.
                HStack(spacing: 0) {
                    LiveBellButton(feedGuid: row.feedGuid, title: row.feedTitle ?? row.title, group: row.group)
                    Button(action: add) {
                        if row.added { Text("Added") } else { Text("Add") }
                    }
                    .buttonStyle(.borderless)
                    .disabled(row.added || adding)
                    .padding(.leading, 8)
                }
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
                liveItemGuid: row.id, title: row.feedTitle ?? row.title, imageUrl: row.imageUrl
            ))
            if let failure = result?.error {
                error = stationErrorText(error: failure, language: appLanguage)
            }
        }
    }
}

@MainActor
struct LiveItemPlaybackRow: View {
    let row: LiveTabRow
    let player: RadioPlayer

    var body: some View {
        if row.showsPlay {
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
            BrowserArtwork(cover: Cover(row.imageUrl, source: .index), color: ColorTokens.feed)
            VStack(alignment: .leading, spacing: 4) {
                ExplicitTitle(title: Text(row.title).foregroundStyle(.primary), isExplicit: row.isExplicit)
                if let feedTitle = row.feedTitle {
                    Text(feedTitle).font(.subheadline).foregroundStyle(.secondary)
                }
                if row.showsLiveDot {
                    LiveDot().font(.caption)
                } else if row.section == .startingSoon, let start = row.scheduledStart {
                    TimelineView(.everyMinute) { context in
                        Text(startTimeText(start: liveStartTime(start: start, now: context.date), language: appLanguage))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if row.showsPlay {
                LivePlayGlyph()
            }
        }
        .frame(minHeight: ItemRow.height)
        .contentShape(Rectangle())
    }
}

private extension LiveTabRow {
    var showsPlay: Bool { canPlay && section != .startingSoon }
}

struct LivePlayGlyph: View {
    var body: some View {
        Image(systemName: "play.fill")
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}
#endif
