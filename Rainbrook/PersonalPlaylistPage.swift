#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct PersonalPlaylistPage: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    let id: String
    let name: String
    let player: RadioPlayer
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @Environment(\.dismiss) private var dismiss
    @State private var selection = ListSelection()
    @State private var showingMore = false
    @State private var moreAnchor: String?
    @State private var addingTracks: [LibraryTrack]?
    @State private var draggedID: String?
    @State private var insertionIndex: Int?
    @State private var showsAll = false
    @State private var headerTitleVisible = true

    private var playlist: PersonalPlaylist? { playlists.contents.playlist(id: id) }
    private var rows: [PersonalEntryRow] { playlist?.entries.map { PersonalEntryRow(entry: $0) } ?? [] }
    /// The listener edits the order of a personal playlist, so the crate gives no Reverse (task 015 §Operator choices).
    private var trackSection: TrackSection { TrackSection(kind: .personalPlaylist, count: rows.count) }
    private var shownRows: [PersonalEntryRow] {
        trackSection.indexes(showsAll: showsAll, reversed: false).map { rows[$0] }
    }
    private var selectable: Set<String> { Set(rows.map(\.id)) }
    private var selected: [PersonalEntryRow] { rows.filter { selection.selected.contains($0.id) } }
    private var moreRows: [PersonalEntryRow] { rows.filter { moreAnchor == nil || $0.id == moreAnchor } }

    private var actions: PageActions { pageActions(kind: .personalPlaylist, canPlay: !rows.isEmpty, hasFunding: false,
                                                        trackCount: UInt32(clamping: rows.count)) }

    var body: some View {
        List {
            if let playlist {
                PageHeaderView(kind: .personalPlaylist, title: playlist.name, subtitle: nil,
                               cover: rows.first?.entry.track.cover,
                               covers: rows.compactMap { $0.entry.track.cover },
                               metadata: PageHeaderText.metadata(playlistMetadataLine(updated: nil)),
                               titleVisible: $headerTitleVisible) {
                    PageActionRow(playState: actions.play, play: { play(at: 0) }, shuffle: {
                        let items = rows.map { $0.entry.track.queueItem }
                        let order = shuffleOrder(count: UInt32(items.count), seed: UInt64.random(in: .min ... .max))
                        player.playContext(order.map { items[Int($0)] }, at: 0, title: playlist.name)
                    }) { Color.clear }
                }

                if let error = playlists.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                tracksSection(playlist)
            } else {
                Text("This playlist was deleted.").foregroundStyle(.secondary)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(PageHeaderText.barTitle(pageTitle: playlist?.name ?? name, headerTitleVisible: headerTitleVisible) ?? "")
        .toolbarRole(.editor)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if selection.isActive {
                    Button(selection.toggleAllTitle(selectable: selectable)) { selection.toggleAll(selectable: selectable) }
                } else {
                    PageHeaderMenu(items: actions.menu, perform: menuAction)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .libraryRowActions(player: player)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if playlist != nil, selection.isActive { selectionBar }
        }
        .modifier(MoreSheet(title: moreAnchor == nil ? (playlist?.name ?? name) : (moreRows.first?.entry.track.title ?? name),
                            isPresented: $showingMore, canPlay: !moreRows.isEmpty, canAdd: false, canRemove: false,
                            canAddToPlaylist: !moreRows.isEmpty, canDeletePlaylist: moreAnchor == nil,
                            canRemoveFromPlaylist: moreAnchor != nil,
                            copyURL: {
                                guard moreAnchor != nil,
                                      case .privateFeed(let source) = moreRows.first?.entry.track.librarySource else { return nil }
                                return source.url
                            }(),
                            perform: { act($0, on: moreRows, anchorID: moreAnchor) }))
        .sheet(isPresented: Binding(get: { addingTracks != nil }, set: { if !$0 { addingTracks = nil } })) {
            if let addingTracks {
                AddToPlaylistSheet(tracks: addingTracks) {}
            }
        }
        .onChange(of: playlist?.entries) { _, _ in
            draggedID = nil
            insertionIndex = nil
        }
    }

    private func tracksSection(_ playlist: PersonalPlaylist) -> some View {
        Section {
            ForEach(shownRows) { row in
                PersonalTrackRow(row: row, entries: playlist.entries, selecting: selection.isActive,
                                 selected: selection.selected.contains(row.id),
                                 draggedID: $draggedID, insertionIndex: $insertionIndex,
                                 play: {
                                     if selection.isActive { selection.toggle(row.id, selectable: selectable) }
                                     else if let index = rows.firstIndex(where: { $0.id == row.id }) { play(at: index) }
                                 }, more: { openMore(row.id) }, move: move)
            }
            if !showsAll, let title = trackSection.showAllTitle {
                Button(title) { showsAll = true }.frame(minHeight: 44)
            }
        } footer: {
            if let total = pageTotalText(durations: rows.map { $0.entry.track.durationSeconds }) {
                Text(total).foregroundStyle(.secondary)
            }
        }
    }

    private func menuAction(_ item: PageMenuItem) {
        switch item {
        case .playNext: act(.playNext, on: rows, anchorID: nil)
        case .addToQueue: act(.addToQueue, on: rows, anchorID: nil)
        case .download: act(.download, on: rows, anchorID: nil)
        case .addToPlaylist: act(.addToPlaylist, on: rows, anchorID: nil)
        case .select: selection.start()
        default: break
        }
    }

    private var selectionBar: some View {
        let tracks = selected.map(\.entry.track)
        return SelectionBar(count: selected.count, unit: .track, removesFromPlaylist: true,
                            canAdd: tracks.contains { !library.contains(trackGuid: $0.trackGuid) },
                            canRemove: !selected.isEmpty,
                            canDownload: tracks.contains { downloads.canDownload($0.trackGuid) },
                            canRemoveDownload: tracks.contains { downloads.hasDownload($0.trackGuid) },
                            download: { act(.download, on: selected, anchorID: selected.first?.id) },
                            removeDownload: { act(.removeDownload, on: selected, anchorID: selected.first?.id) },
                            done: { selection.end() },
                            add: { act(.addToLibrary, on: selected, anchorID: selected.first?.id) },
                            remove: { act(.removeFromPlaylist, on: selected, anchorID: selected.first?.id) })
    }

    private func openMore(_ anchor: String?) {
        moreAnchor = anchor
        showingMore = true
    }

    private func play(at index: Int) {
        player.playContext(rows.map { $0.entry.track.queueItem }, at: index, title: playlist?.name ?? name)
    }

    private func move(_ source: IndexSet, _ destination: Int) {
        undoCenter.action()
        playlists.change(.move(playlistId: id, from: source.map { UInt32(clamping: $0) }, to: UInt32(clamping: destination)))
    }

    private func act(_ action: MoreAction, on affected: [PersonalEntryRow], anchorID: String?) {
        guard let playlist else { return }
        selection.end()
        moreAnchor = anchorID
        let tracks = affected.map(\.entry.track)
        let titles = tracks.map(\.title)
        switch action {
        case .addToPlaylist:
            addingTracks = tracks
        case .deletePlaylist:
            if let before = playlists.change(.delete(playlistId: id)) {
                undoCenter.removed(Removal(item: .playlist, title: playlist.name, count: 1),
                                   undo: .playlists(before: before, reopen: id))
                dismiss()
            }
        case .removeFromPlaylist:
            if let before = playlists.change(.remove(playlistId: id, entryIds: affected.map(\.entry.id))) {
                undoCenter.removed(Removal(item: .track, title: titles.first ?? "", count: UInt32(clamping: titles.count)),
                                   undo: .playlists(before: before, reopen: nil))
            }
        case .playNext, .addToQueue:
            addToUpNext(action, items: tracks.map(\.queueItem), player: player, undoCenter: undoCenter)
        default:
            performLibraryAction(action, release: nil, tracks: tracks, titles: titles, unit: .track,
                                           library: library, downloads: downloads, undoCenter: undoCenter)
        }
    }
}

private struct PersonalEntryRow: Identifiable, Sendable {
    let entry: PersonalPlaylistEntry
    var id: String { entry.id }
}

private struct PersonalTrackRow: View {
    let row: PersonalEntryRow
    let entries: [PersonalPlaylistEntry]
    let selecting: Bool
    let selected: Bool
    @Binding var draggedID: String?
    @Binding var insertionIndex: Int?
    let play: () -> Void
    let more: () -> Void
    let move: (IndexSet, Int) -> Void

    var body: some View {
        Group {
            if entries.count >= 2 {
                ReorderRow(item: row.entry, items: entries, draggedID: $draggedID,
                           insertionIndex: $insertionIndex, move: move) { label }
                    .accessibilityAction(named: "Move Up") {
                        if let index, index > 0 { move(IndexSet(integer: index), index - 1) }
                    }
                    .accessibilityAction(named: "Move Down") {
                        if let index, index + 1 < entries.count { move(IndexSet(integer: index), index + 2) }
                    }
            } else { label }
        }
    }

    private var index: Int? { entries.firstIndex { $0.id == row.entry.id } }

    private var label: some View {
        HStack {
            Button(action: play) {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    TrackRowLabel(trackGuid: row.entry.track.trackGuid, title: row.entry.track.title,
                                  subtitle: row.entry.track.isPrivate ? (try? privateTrackRow(track: row.entry.track).secondLine) ?? "" : row.entry.track.artist, cover: row.entry.track.cover,
                                  duration: row.entry.track.durationSeconds.map(Int.init), layout: .manyReleases, isPrivate: row.entry.track.isPrivate,
                                  addTarget: LibraryAdd(.tracks(tracks: [row.entry.track])), anchorID: row.id,
                                  more: more, selecting: selecting)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            if !selecting { MoreButton(action: more) }
        }
        .libraryRowFailure(anchorID: row.id)
    }
}
#endif
