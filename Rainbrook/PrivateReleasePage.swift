#if os(iOS)
import SwiftUI
import RainbrookCore

@MainActor
struct PrivateReleasePage: View {
    let feedGuid: String
    let title: String
    let player: RadioPlayer
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @State private var showingMore = false
    @State private var playlistTracks: [LibraryTrack]?
    @State private var message: ActionMessage?
    @State private var selection = ListSelection()
    @State private var before: [LibraryTrack] = []

    private var release: LibraryRelease? { library.contents.releases.first { $0.feedGuid == feedGuid } }
    private var tracks: [LibraryTrack] { release?.tracks ?? [] }
    private var selected: [LibraryTrack] { tracks.filter { selection.selected.contains($0.id) } }
    private var selectable: Set<String> { Set(tracks.map(\.id)) }
    private var copyURL: String? {
        guard case .privateFeed(let source) = release?.librarySource else { return nil }
        return source.url
    }

    var body: some View {
        List {
            if let release {
                PageHeaderView(kind: .release, title: release.title,
                               subtitle: nil, cover: release.cover,
                               covers: [release.cover].compactMap { $0 }, typeWord: release.typeWord) {
                    Button {
                        clear()
                        player.playContext(tracks.map(\.queueItem), at: 0, title: release.title)
                    } label: {
                        Label("Play", systemImage: "play.fill").frame(minHeight: 44).foregroundStyle(Color.onAccent)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(tracks.isEmpty)
                    MoreButton { showingMore = true }
                }
            }
            if let message, message.anchorID == nil {
                ActionMessageRow(text: message.text) { undo(message) }
            }
            LibraryListSections(rows: tracks, sort: .aToZ, view: .rows, keepsOrder: true,
                                before: before, message: message, undo: undo) { track in
                LibraryTrackRow(track: track, tracks: tracks, player: player, view: .rows,
                                selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                toggle: { selection.toggle(track.id, selectable: selectable) },
                                perform: { act($0, tracks: [track], wholeRelease: false) },
                                contextTitle: release?.title ?? title)
            }
        }
        .listStyle(.plain)
        .durationColumn(for: tracks.map { $0.durationSeconds.map(Int.init) })
        .navigationTitle(release?.title ?? title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(selection.isActive ? selection.toggleAllTitle(selectable: selectable) : "Select") {
                    clear()
                    if selection.isActive { selection.toggleAll(selectable: selectable) }
                    else { selection.start() }
                }
                .frame(minWidth: 44, minHeight: 44)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                SelectionBar(count: selected.count, unit: .track, isLibrary: true, canAdd: false,
                             canRemove: !selected.isEmpty,
                             canDownload: selected.contains { downloads.canDownload($0.trackGuid) },
                             canRemoveDownload: selected.contains { downloads.hasDownload($0.trackGuid) },
                             download: { act(.download, tracks: selected, wholeRelease: false) },
                             removeDownload: { act(.removeDownload, tracks: selected, wholeRelease: false) },
                             done: { selection.end() }, add: {},
                             remove: { act(.removeFromLibrary, tracks: selected, wholeRelease: false) })
            }
        }
        .modifier(MoreSheet(title: release?.title ?? title, isPresented: $showingMore,
                            canPlay: !tracks.isEmpty, canAdd: false, canRemove: release != nil,
                            canDownload: tracks.contains { downloads.canDownload($0.trackGuid) },
                            canRemoveDownload: tracks.contains { downloads.hasDownload($0.trackGuid) },
                            canAddToPlaylist: !tracks.isEmpty, copyURL: copyURL,
                            perform: { act($0, tracks: tracks, wholeRelease: true) }))
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks, anchorID: nil) { message = $0 }
            }
        }
        .clearsActionMessage($message)
        .commitsDownloadDeletions(message, downloads: downloads)
    }

    private func clear() {
        if let message { downloads.commit(message) }
        message = nil
        playlists.message = nil
    }

    private func undo(_ captured: ActionMessage) {
        undoAction(captured, library: library, player: player, playlists: playlists)
        message = nil
    }

    private func act(_ action: MoreAction, tracks affected: [LibraryTrack], wholeRelease: Bool) {
        clear()
        selection.end()
        before = tracks
        let anchor = wholeRelease ? nil : affected.first?.id
        if action == .addToPlaylist { playlistTracks = affected; return }
        if action == .playNext || action == .addToQueue {
            message = queueActionMessage(action, items: affected.map(\.queueItem), titles: affected.map(\.title),
                                         anchorID: anchor, player: player)
        } else {
            message = libraryActionMessage(action, release: wholeRelease ? release : nil, tracks: affected,
                                           titles: wholeRelease ? [release?.title ?? title] : affected.map(\.title),
                                           unit: wholeRelease ? .release : .track, anchorID: anchor,
                                           library: library, downloads: downloads)
        }
    }
}
#endif
