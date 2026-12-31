#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// The state icon of the player screen (ADR 0058 item 51). In each state, a tap opens a menu. The crate gives the
/// items (musicindex ADR 0179 R-LIBRARY-6).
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

    /// The mark of a track that the phone keeps. A song that the phone does not keep has no mark here.
    private var isExplicit: Bool {
        trackGuid.flatMap { keptTrack($0, library: library, playlists: playlists) }?.isExplicit == true
    }

    var body: some View {
        let state = trackGuid.map { downloads.state(trackGuid: $0, library: library) } ?? .notInLibrary
        let reason = trackGuid.flatMap { downloads.waitReason(trackGuid: $0) }
        // The menu does not hold the icon, so the progress and its word do not draw an open menu again.
        LibraryStateIcon(state: state, tap: nil, hasColumn: true)
            .frame(width: 44, height: 44)
            .accessibilityHidden(true)
            .overlay {
                StateMenu(
                    items: MusicIndexFFI.trackRowActions(input: TrackRowInput(
                        // `playable` and `privateFeed` have no effect in the player.
                        playBlock: playBlock(isExplicit: isExplicit), place: .player, state: state, selecting: false, playable: true, privateFeed: false, hasGuids: false
                    ), language: appLanguage).menu,
                    isPrivate: trackGuid.map { isPrivateKey(key: $0) } == true,
                    addTarget: addTarget, perform: perform
                )
                .equatable()
                .disabled(trackGuid == nil || addTarget == nil || actions == nil)
                .accessibilityLabel(libraryItemWordWithReason(state: state, reason: reason, language: appLanguage))
                .accessibilityIdentifier("songStateButton")
            }
    }

    private func perform(_ action: TrackRowAction) {
        guard let trackGuid, let addTarget, let actions else { return }
        if action == .addToLibrary || action == .addToPlaylist || action == .download { undoCenter.action() }
        performTrackAction(action, trackGuid: trackGuid, addTarget: addTarget, anchorID: trackGuid, actions: actions,
                           client: follows.client, library: library, playlists: playlists,
                           downloads: downloads, undoCenter: undoCenter)
    }
}

/// The player screen draws again each second. An open menu that draws again pulses, as in `PlayerInfoMenu`.
@MainActor
private struct StateMenu: View, Equatable {
    let items: [TrackRowItem]
    let isPrivate: Bool
    let addTarget: LibraryAddTarget?
    let perform: (TrackRowAction) -> Void

    /// The closure is not compared. It uses the song of `addTarget`, which is compared.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.items == rhs.items && lhs.isPrivate == rhs.isPrivate && lhs.addTarget == rhs.addTarget
    }

    var body: some View {
        Menu {
            ForEach(items, id: \.action) { item in
                Button { perform(item.action) } label: {
                    ActionLabel(item.label, glyph: SlideGlyph.forAction(item.action, isPrivate: isPrivate).glyph)
                }
            }
            // musicindex ADR 0154 R-SLIDEICON-2 item 2: a glyph has the text color of the menu.
            .tint(.primary)
        } label: {
            Color.clear.frame(width: 44, height: 44).contentShape(Rectangle())
        }
        // A menu that opens above its button otherwise shows its items from the last to the first.
        .menuOrder(.fixed)
    }
}
#endif
