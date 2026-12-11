#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct LiveView: View {
    let player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    @State private var pendingDeletion: StationDeletion?
    @State private var stationEditorTarget: StationEditorTarget?
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        List {
            if let line = FilterStateText.line(follows.liveTab.filter) {
                Text(line).foregroundStyle(.secondary)
            }
            if LiveTab.needsFollow(follows.list) {
                Text("Follow an artist in Search to see their live items here.")
            } else {
                if case .failed(let text) = follows.liveTab.state {
                    Text(text)
                        .foregroundStyle(.secondary)
                }
                LiveItemsSection(title: "Live now", rows: follows.liveTab.liveNow, player: player)
                LiveItemsSection(title: "Starting soon", rows: follows.liveTab.startingSoon, player: player)
            }
            StationsSection(
                player: player, trackInfo: trackInfo, pending: $pendingDeletion, editorTarget: $stationEditorTarget
            )
            if !LiveTab.needsFollow(follows.list) {
                LiveItemsSection(title: "Recently live", rows: follows.liveTab.recentlyLive, player: player)
                NewArtistReleases(rows: follows.liveTab.newReleases)
            }
        }
        .libraryRowActionMessages(player: player)
        .clearsActionMessage($pendingDeletion)
        .stationEditorSheet(
            target: $stationEditorTarget, player: player, trackInfo: trackInfo, pending: $pendingDeletion
        )
        .task {
            await follows.openLive(isActive: scenePhase == .active)
            for await view in await follows.liveRunner.views {
                guard !Task.isCancelled else { break }
                follows.receiveLive(view)
                player.updateLiveItemStatus(view.liveNow)
            }
        }
        .task(id: follows.list) { await follows.refreshLiveFollows() }
        .task(id: SavedCatalogFilter.shared.filter) { await follows.refreshLiveFollows() }
        .onDisappear { Task { await follows.liveRunner.send(.closed) } }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            Task {
                if newPhase == .active {
                    await follows.liveRunner.send(.appResumed(nowMs: SearchListRunner.nowMs(),
                                                              unixSecs: Int64(Date().timeIntervalSince1970)))
                } else if oldPhase == .active { await follows.liveRunner.send(.appPaused) }
            }
        }
    }
}

@MainActor
struct LiveItemsSection: View {
    let title: LocalizedStringKey
    let rows: [LiveTabRow]
    let player: RadioPlayer

    var body: some View {
        if !rows.isEmpty {
            Section(title) {
                ForEach(rows) { row in
                    LiveItemPlaybackRow(row: row, player: player)
                }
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
                                        addTarget: .releaseFeed(feedGuid: row.id))
                    }
                    .libraryRowMessage(anchorID: row.id)
                }
            }
        }
    }
}
#endif
