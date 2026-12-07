#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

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
            if LiveTab.needsFollow(follows.list) {
                Text("Follow an artist in Search to see their live items here.")
            } else {
                if follows.liveTab.isUnavailable {
                    Text("musicindex is not available")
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
        .clearsActionMessage($pendingDeletion)
        .stationEditorSheet(
            target: $stationEditorTarget, player: player, trackInfo: trackInfo, pending: $pendingDeletion
        )
        .task(id: FollowReadID(follows: follows.list.follows, isActive: scenePhase == .active)) {
            await refreshWhileVisible()
        }
    }

    private func refreshWhileVisible() async {
        while !Task.isCancelled, scenePhase == .active {
            await follows.refresh(includeLive: true)
            guard !Task.isCancelled else { return }
            player.updateLiveItemStatus(follows.liveTab.liveNow)
            do { try await Task.sleep(for: .seconds(LiveTab.readInterval)) }
            catch { return }
        }
    }
}

@MainActor
struct LiveItemsSection: View {
    let title: LocalizedStringKey
    let rows: [LiveTab.Row]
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
    let row: LiveTab.Row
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
    let row: LiveTab.Row

    var body: some View {
        HStack(spacing: 12) {
            BrowserArtwork(url: row.imageURL, color: ColorTokens.feed)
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
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}

private struct NewArtistReleases: View {
    let rows: [LiveTab.Release]

    var body: some View {
        if !rows.isEmpty {
            Section("New from your artists") {
                ForEach(rows) { row in
                    NavigationLink(value: BrowserRoute.release(feedGuid: row.id, title: row.title)) {
                        HStack(spacing: 12) {
                            BrowserArtwork(url: row.imageURL, color: ColorTokens.feed)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(row.title)
                                if let artist = row.artist {
                                    Text(artist).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(minHeight: 44)
                    }
                }
            }
        }
    }
}
#endif
