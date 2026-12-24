#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// The state icon of the player screen (ADR 0058 item 51). In each state, a tap opens a menu. The crate gives the
/// items (musicindex ADR 0126 R-LIBRARY-6).
@MainActor
struct PlayerStateMenu: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @Environment(\.libraryRowActions) private var actions
    /// Nil when the song has no identity. The icon is then not active.
    let trackGuid: String?
    let addTarget: LibraryAddTarget?

    var body: some View {
        let state = trackGuid.map { downloads.state(trackGuid: $0, library: library) } ?? .notInLibrary
        // The menu does not hold the icon, so the progress and its word do not draw an open menu again.
        LibraryStateIcon(state: state, tap: nil, hasColumn: true)
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
            .overlay {
                StateMenu(
                    items: MusicIndexFFI.trackRowActions(input: TrackRowInput(
                        // `playable` and `privateFeed` have no effect in the player.
                        place: .player, state: state, selecting: false, playable: true, privateFeed: false
                    ), language: appLanguage).menu,
                    addTarget: addTarget, perform: perform
                )
                .equatable()
                .disabled(trackGuid == nil || addTarget == nil || actions == nil)
                .accessibilityLabel(libraryItemWord(state: state, language: appLanguage))
                .accessibilityIdentifier("songStateButton")
            }
    }

    private func perform(_ action: TrackRowAction) {
        guard let trackGuid, let addTarget, let actions else { return }
        if action == .addToLibrary || action == .addToPlaylist || action == .download { undoCenter.action() }
        if let track = keptTrack(trackGuid, library: library, playlists: playlists) {
            performLibraryTrackRowAction(
                action, track: track, anchorID: trackGuid, actions: actions, client: follows.client,
                library: library, downloads: downloads, undoCenter: undoCenter
            ) { mapped in
                actions.perform(mapped, item: LibraryMoreItem(track: track, anchorID: trackGuid),
                                library: library, downloads: downloads, undoCenter: undoCenter)
            }
        } else if action == .addToPlaylist {
            actions.addToPlaylist(addTarget, anchorID: trackGuid, client: follows.client, library: library, undoCenter: undoCenter)
        } else if action == .addToLibrary || action == .download {
            actions.add(addTarget, anchorID: trackGuid, client: follows.client, library: library,
                        downloads: downloads, undoCenter: undoCenter, download: action == .download)
        }
    }
}

/// The player screen draws again each second. An open menu that draws again pulses, as in `PlayerInfoMenu`.
@MainActor
private struct StateMenu: View, Equatable {
    let items: [TrackRowItem]
    let addTarget: LibraryAddTarget?
    let perform: (TrackRowAction) -> Void

    /// The closure is not compared. It uses the song of `addTarget`, which is compared.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.items == rhs.items && lhs.addTarget == rhs.addTarget
    }

    var body: some View {
        Menu {
            ForEach(visibleMenuItems(items, report: .report, action: \.action), id: \.action) { item in
                Button { perform(item.action) } label: {
                    Label(item.label, systemImage: SlideGlyph.forAction(item.action).symbol)
                }
            }
        } label: {
            Color.clear.frame(width: 44, height: 44).contentShape(Rectangle())
        }
        // A menu that opens above its button otherwise shows its items from the last to the first.
        .menuOrder(.fixed)
    }
}
#endif
