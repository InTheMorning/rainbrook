#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct PersonalPlaylistPage: View {
    let id: UUID
    let name: String
    let player: RadioPlayer
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @Environment(\.dismiss) private var dismiss
    @State private var selection = ListSelection()
    @State private var message: ActionMessage?
    @State private var before: [PersonalEntryRow] = []
    @State private var showingMore = false
    @State private var moreAnchor: String?
    @State private var addingTracks: [LibraryTrack]?
    @State private var draggedID: UUID?
    @State private var insertionIndex: Int?
    @State private var showsAll = false

    private var playlist: PersonalPlaylist? { playlists.contents.playlist(id: id) }
    private var rows: [PersonalEntryRow] { playlist?.entries.map { PersonalEntryRow(entry: $0) } ?? [] }
    /// The listener edits the order of a personal playlist, so it has no reverse (task 015 §Operator choices).
    private var trackSection: TrackSection { TrackSection(count: rows.count, reversible: false) }
    private var shownRows: [PersonalEntryRow] {
        trackSection.indexes(showsAll: showsAll, reversed: false).map { rows[$0] }
    }
    private var selectable: Set<String> { Set(rows.map(\.id)) }
    private var selected: [PersonalEntryRow] { rows.filter { selection.selected.contains($0.id) } }
    private var moreRows: [PersonalEntryRow] { rows.filter { moreAnchor == nil || $0.id == moreAnchor } }

    var body: some View {
        List {
            if let playlist {
                PageHeaderView(kind: .personalPlaylist, title: playlist.name, subtitle: nil,
                               cover: rows.first?.entry.track.cover,
                               covers: rows.compactMap { $0.entry.track.cover },
                               typeWord: "Your playlist · on this iPhone") {
                    ForEach(Array(pageActions(kind: .personalPlaylist, canPlay: !rows.isEmpty,
                                                     hasFunding: false).enumerated()), id: \.offset) { _, action in
                        if action == .play {
                            Button { clear(); play(at: 0) } label: {
                                Label("Play", systemImage: "play.fill").frame(minWidth: 44, minHeight: 44)
                                    .foregroundStyle(Color.onAccent)
                            }
                            .buttonStyle(.borderedProminent)
                        } else if action == .more {
                            Button { openMore(nil) } label: {
                                Label("More", systemImage: "ellipsis").frame(minWidth: 44, minHeight: 44)
                            }
                        }
                    }
                }
                if let message, message.anchorID == nil {
                    ActionMessageRow(text: message.text) { undo(message) }
                }
                if let error = playlists.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                tracksSection(playlist)
                    .durationColumn(for: playlist.entries.map { $0.track.durationSeconds.map(Int.init) })
            } else {
                Text("This playlist was deleted.").foregroundStyle(.secondary)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color(uiColor: .systemBackground))
        .navigationTitle(playlist?.name ?? name)
        .navigationBarTitleDisplayMode(.inline)
        .libraryRowActionMessages(player: player)
        .clearsActionMessage($message)
        .commitsDownloadDeletions(message, downloads: downloads)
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
                AddToPlaylistSheet(tracks: addingTracks, anchorID: moreAnchor) { message = $0 }
            }
        }
        .onChange(of: playlist?.entries) { _, _ in
            draggedID = nil
            insertionIndex = nil
        }
    }

    private func tracksSection(_ playlist: PersonalPlaylist) -> some View {
        Section {
            ForEach(ActionRows.rows(before: before, after: shownRows, message: message)) { row in
                switch row {
                case .row(let row):
                    PersonalTrackRow(row: row, entries: playlist.entries, selecting: selection.isActive,
                                     selected: selection.selected.contains(row.id),
                                     draggedID: $draggedID, insertionIndex: $insertionIndex,
                                     play: {
                                         clear()
                                         if selection.isActive { selection.toggle(row.id, selectable: selectable) }
                                         else if let index = rows.firstIndex(where: { $0.id == row.id }) { play(at: index) }
                                     }, more: { openMore(row.id) }, move: move)
                case .message(let captured, _):
                    ActionMessageRow(text: captured.text) { undo(captured) }
                }
            }
            if !showsAll, let title = trackSection.showAllTitle {
                Button(title) { showsAll = true }.frame(minHeight: 44)
            }
        } header: {
            HStack {
                Text("Tracks")
                Spacer()
                Button(selection.isActive ? selection.toggleAllTitle(selectable: selectable) : "Select") {
                    clear()
                    if selection.isActive { selection.toggleAll(selectable: selectable) }
                    else { selection.start() }
                }
                .frame(minHeight: 44)
            }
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
                            done: { clear(); selection.end() },
                            add: { act(.addToLibrary, on: selected, anchorID: selected.first?.id) },
                            remove: { act(.removeFromPlaylist, on: selected, anchorID: selected.first?.id) })
    }

    private func clear() {
        if let message { downloads.commit(message) }
        message = nil
        playlists.message = nil
    }

    private func openMore(_ anchor: String?) {
        clear()
        moreAnchor = anchor
        showingMore = true
    }

    private func play(at index: Int) {
        player.playContext(rows.map { $0.entry.track.queueItem }, at: index, title: playlist?.name ?? name)
    }

    private func undo(_ captured: ActionMessage) {
        undoAction(captured, library: library, player: player, playlists: playlists)
        message = nil
    }

    private func move(_ source: IndexSet, _ destination: Int) {
        guard let playlist, let index = source.first, playlist.entries.indices.contains(index) else { return }
        let entry = playlist.entries[index]
        clear()
        before = rows
        let position = min(max(destination - source.filter { $0 < destination }.count, 0), rows.count - source.count) + 1
        message = playlists.change(text: ActionMessageText.moved(entry.track.title, position: position),
                                   anchorID: entry.id.uuidString) { $0.move(in: id, from: source, to: destination) }
    }

    private func act(_ action: MoreAction, on affected: [PersonalEntryRow], anchorID: String?) {
        guard let playlist else { return }
        clear()
        selection.end()
        before = rows
        moreAnchor = anchorID
        let tracks = affected.map(\.entry.track)
        let titles = tracks.map(\.title)
        switch action {
        case .addToPlaylist:
            addingTracks = tracks
        case .deletePlaylist:
            let deleted = playlists.change(text: ActionMessageText.deletedPlaylist(playlist.name),
                                           anchorID: id.uuidString, reopen: id) { $0.delete(id: id) }
            if let deleted {
                playlists.message = deleted
                dismiss()
            }
        case .removeFromPlaylist:
            let name = ActionMessageText.name(titles: titles, unit: .track)
            message = playlists.change(text: ActionMessageText.removedFromPlaylist(name, playlist: playlist.name),
                                       anchorID: anchorID) {
                $0.remove(entryIDs: Set(affected.map(\.entry.id)), from: id)
            }
        case .playNext, .addToQueue:
            message = queueActionMessage(action, items: tracks.map(\.queueItem), titles: titles,
                                         anchorID: anchorID, player: player)
        default:
            message = libraryActionMessage(action, release: nil, tracks: tracks, titles: titles, unit: .track,
                                           anchorID: anchorID, library: library, downloads: downloads)
        }
    }
}

private struct PersonalEntryRow: Identifiable, Sendable {
    let entry: PersonalPlaylistEntry
    var id: String { entry.id.uuidString }
}

private struct PersonalTrackRow: View {
    let row: PersonalEntryRow
    let entries: [PersonalPlaylistEntry]
    let selecting: Bool
    let selected: Bool
    @Binding var draggedID: UUID?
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
                                  subtitle: row.entry.track.isPrivate ? PrivateFeedText.row(row.entry.track).secondLine : row.entry.track.artist, cover: row.entry.track.cover,
                                  duration: row.entry.track.durationSeconds.map(Int.init), number: index.map { $0 + 1 }, isPrivate: row.entry.track.isPrivate,
                                  addTarget: .tracks(tracks: [row.entry.track]), anchorID: row.id,
                                  more: more, selecting: selecting)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            if !selecting { MoreButton(action: more) }
        }
        .libraryRowMessage(anchorID: row.id)
    }
}
#endif
