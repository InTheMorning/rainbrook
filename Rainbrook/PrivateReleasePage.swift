#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct PrivateReleasePage: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    let feedGuid: String
    let title: String
    let player: RadioPlayer
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @State private var showingMore = false
    @State private var headerTitleVisible = true
    @State private var playlistTracks: [LibraryTrack]?
    @State private var selection = ListSelection()
    @State private var reversed = false

    private var release: LibraryRelease? { library.contents.releases.first { $0.feedGuid == feedGuid } }
    private var tracks: [LibraryTrack] { release?.tracks ?? [] }
    /// ADR 0048 item 35: from 8 tracks, the page has Reverse, as a public release page has. The page shows each track.
    private var trackSection: TrackSection { TrackSection(kind: .release, count: tracks.count) }
    private var shownTracks: [LibraryTrack] {
        let tracks = tracks
        return trackSection.indexes(showsAll: true, reversed: reversed).map { tracks[$0] }
    }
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
                               covers: [release.cover].compactMap { $0 },
                               metadata: release.typeWord, titleVisible: $headerTitleVisible) {
                    PageActionRow(playState: tracks.isEmpty ? .notAvailable : .available,
                                  play: { player.playContext(tracks.map(\.queueItem), at: 0, title: release.title) },
                                  shuffle: {
                        let items = tracks.map(\.queueItem)
                        let order = shuffleOrder(count: UInt32(items.count), seed: UInt64.random(in: .min ... .max))
                        player.playContext(order.map { items[Int($0)] }, at: 0, title: release.title)
                    }) {
                        ReleaseLibraryAction(state: downloads.state(release: release, library: library),
                                             release: release, canAdd: false, add: {},
                                             more: { showingMore = true })
                    }
                }
            }

            LibraryListSections(rows: shownTracks, sort: .aToZ, view: .rows, keepsOrder: true) { track in
                LibraryTrackRow(track: track, tracks: shownTracks, player: player, view: .rows,
                                selecting: selection.isActive, selected: selection.selected.contains(track.id),
                                toggle: { selection.toggle(track.id, selectable: selectable) },
                                perform: { act($0, tracks: [track], wholeRelease: false) },
                                contextTitle: release?.title ?? title)
            }
            if let total = pageTotalText(durations: tracks.map { $0.durationSeconds }) {
                Text(total).font(.footnote).foregroundStyle(.secondary).listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .durationColumn(for: tracks.map { $0.durationSeconds.map(Int.init) })
        .navigationTitle(PageHeaderText.barTitle(pageTitle: release?.title ?? title, headerTitleVisible: headerTitleVisible) ?? "")
        .toolbarRole(.editor)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !selection.isActive { MoreButton { showingMore = true } }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(selection.isActive ? selection.toggleAllTitle(selectable: selectable) : "Select") {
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
                            reverse: trackSection.reverseItem(reversed: reversed),
                            toggleReverse: { reversed.toggle() },
                            perform: { act($0, tracks: tracks, wholeRelease: true) }))
        .sheet(isPresented: Binding(get: { playlistTracks != nil }, set: { if !$0 { playlistTracks = nil } })) {
            if let playlistTracks {
                AddToPlaylistSheet(tracks: playlistTracks) {}
            }
        }
    }

    private func act(_ action: MoreAction, tracks affected: [LibraryTrack], wholeRelease: Bool) {
        selection.end()
        if action == .addToPlaylist { playlistTracks = affected; return }
        if action == .playNext || action == .addToQueue {
            addToUpNext(action, items: affected.map(\.queueItem), player: player, undoCenter: undoCenter)
        } else {
            performLibraryAction(action, release: wholeRelease ? release : nil, tracks: affected,
                                           titles: wholeRelease ? [release?.title ?? title] : affected.map(\.title),
                                           unit: wholeRelease ? .release : .track,
                                           library: library, downloads: downloads, undoCenter: undoCenter)
        }
    }
}
#endif
