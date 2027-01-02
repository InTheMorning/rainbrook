#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// Reads the models, and draws the page again only when a value of the page changed. The Library model changes at each
/// text in Search, also while this page is open in another tab.
@MainActor
struct PersonalPlaylistPage: View {
    let id: String
    let name: String
    let player: RadioPlayer
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel

    var body: some View {
        let playlist = playlists.contents.playlist(id: id)
        PersonalPlaylistContent(
            input: .init(id: id, name: name, playlist: playlist, actions: actions(playlist),
                         errors: [playlists.error, library.error].compactMap { $0 }),
            player: player, playlists: playlists, library: library, downloads: downloads
        )
        .equatable()
    }

    private func actions(_ playlist: PersonalPlaylist?) -> PageActions {
        let tracks: [(trackGuid: String?, playBlock: PlayBlock?)] = playlist?.entries.map {
            ($0.track.trackGuid, playBlock(isExplicit: $0.track.isExplicit))
        } ?? []
        let states = pageDownloads(tracks: tracks, trackCount: tracks.count) {
            downloads.state(trackGuid: $0, library: library)
        }
        return pageActions(kind: .personalPlaylist, group: .music, canPlay: !tracks.isEmpty, hasFunding: false, hasInformation: false,
                           trackCount: UInt32(clamping: tracks.count), completeTracks: true, downloads: states, library: nil,
                           privateFeed: false, language: appLanguage)
    }
}

private struct PersonalPlaylistContent: View, Equatable {
    struct Input: Equatable, Sendable {
        let id: String
        let name: String
        let playlist: PersonalPlaylist?
        let actions: PageActions
        let errors: [String]
    }

    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.dismiss) private var dismiss
    let input: Input
    let player: RadioPlayer
    // This view does not observe the models. `input` has each value that it shows.
    let playlists: PersonalPlaylistsModel
    let library: LibraryModel
    let downloads: DownloadModel
    @State private var selection = ListSelection()
    @State private var addingTracks: [LibraryTrack]?
    @State private var showsAll = false
    @State private var reversed = false
    @State private var headerTitleVisible = true

    nonisolated static func == (left: Self, right: Self) -> Bool { left.input == right.input }

    private var id: String { input.id }
    private var name: String { input.name }
    private var playlist: PersonalPlaylist? { input.playlist }
    private var rows: [PersonalEntryRow] { playlist?.entries.map { PersonalEntryRow(entry: $0) } ?? [] }
    private var section: TrackSection { TrackSection(kind: .personalPlaylist, count: playlist?.entries.count ?? 0) }
    private var canMove: Bool { section.canMove(reversed: reversed) }
    private var selectable: Set<String> {
        Set(rows.filter { playBlock(isExplicit: $0.entry.track.isExplicit) == nil }.map(\.id))
    }
    private var selected: [PersonalEntryRow] { rows.filter { selection.selected.contains($0.id) } }

    var body: some View {
        let actions = input.actions
        let rows = rows
        let section = section
        let shownRows = section.indexes(showsAll: showsAll, reversed: reversed).map { rows[$0] }
        List {
            if let playlist {
                PageHeaderView(kind: .personalPlaylist, title: playlist.name, isExplicit: false, subtitle: nil,
                               cover: nil, entityArtwork: EntityArtworkInput.personalPlaylist(playlist).resolve(),
                               covers: rows.compactMap { $0.entry.track.cover },
                               metadata: appText("Your playlist · on this iPhone"),
                               titleVisible: $headerTitleVisible) {
                    PageActionRow(playState: actions.play, play: { action in
                        performPagePlay(action, items: rows.map { $0.entry.track.queueItem }, title: playlist.name, page: queuePage,
                                        player: player, undoCenter: undoCenter)
                    }, shuffle: {
                        let items = shuffledQueueItems(rows.map { $0.entry.track.queueItem })
                        playPageItems(items, title: playlist.name, page: queuePage, player: player, undoCenter: undoCenter)
                    }) { Color.clear }
                }

                ForEach(input.errors, id: \.self) { Text($0).foregroundStyle(Color(token: ColorTokens.danger)) }
                tracksSection(playlist, rows: rows, shownRows: shownRows, showAllTitle: showsAll ? nil : section.showAllTitle)
            } else {
                Text("This playlist was deleted.").foregroundStyle(.textMuted)
            }
        }
        .environment(\.isLibraryList, true)
        .earlyCoverList(EarlyCoverRow.rows(shownRows, id: \.id, width: 48) { $0.entry.track.cover })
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
                    PageHeaderMenu(actions: actions, reverse: section.reverseItem(reversed: reversed), perform: menuAction)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .keepsSelection($selection, in: selectable)
        .libraryRowActions(player: player)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if playlist != nil, selection.isActive {
                PersonalSelectionBar(selected: selected, perform: { act($0, on: selected) }, done: { selection.end() })
            }
        }
        .sheet(isPresented: Binding(get: { addingTracks != nil }, set: { if !$0 { addingTracks = nil } })) {
            if let addingTracks {
                AddToPlaylistSheet(tracks: addingTracks, selected: addingTracks.count) {}
            }
        }
    }

    private func tracksSection(_ playlist: PersonalPlaylist, rows: [PersonalEntryRow], shownRows: [PersonalEntryRow],
                               showAllTitle: String?) -> some View {
        Section {
            ForEach(shownRows) { row in
                PersonalTrackRow(row: row, entries: playlist.entries, selecting: selection.isActive,
                                 selected: selection.selected.contains(row.id),
                                 play: {
                                     if selection.isActive { selection.toggle(row.id, selectable: selectable) }
                                     else if let index = rows.firstIndex(where: { $0.id == row.id }) { play(at: index) }
                                 }, perform: { act($0, on: [row]) }, canMove: canMove, move: move)
                    .earlyCoverRow(row.id)
                    .moveDisabled(!canMove)
            }
            .onMove(perform: move)
            if let showAllTitle {
                Button(showAllTitle) { showsAll = true }.frame(minHeight: 44)
            }
        } footer: {
            if let total = pageTotalText(durations: rows.map { $0.entry.track.durationSeconds }, language: appLanguage) {
                Text(total).foregroundStyle(.textMuted)
            }
        }
    }

    private func menuAction(_ item: PageMenuItem) {
        switch item {
        case .playNext: act(.playNext, on: rows)
        case .addToQueue: act(.addToQueue, on: rows)
        case .download: act(.download, on: rows)
        case .removeDownloads:
            act(.removeDownload, on: rows, removedItem: rows.count > 1 ? .allDownloads : .download)
        case .addToPlaylist: act(.addToPlaylist, on: rows)
        case .select: selection.start()
        case .reverseOrder: reversed.toggle()
        case .deletePlaylist: deletePlaylist()
        default: break
        }
    }

    /// ADR 0044 item 49: the page closes, and **Undo** opens it again.
    private func deletePlaylist() {
        guard let playlist, let before = playlists.change(.delete(playlistId: id)) else { return }
        undoCenter.removed(Removal(item: .playlist, title: playlist.name, count: 1),
                           undo: .playlists(before: before, reopen: id))
        dismiss()
    }

    private func play(at index: Int) {
        playTrackRow(rows.map { $0.entry.track.queueItem }, at: index, title: playlist?.name ?? name, page: queuePage,
                     player: player, undoCenter: undoCenter)
    }

    private var queuePage: QueuePage? { QueueContextPage.personalPlaylist(id: id).queuePage }

    private func move(_ source: IndexSet, _ destination: Int) {
        guard canMove else { return }
        undoCenter.action()
        playlists.change(.move(playlistId: id, from: source.map { UInt32(clamping: $0) }, to: UInt32(clamping: destination)))
    }

    private func act(_ action: MoreAction, on affected: [PersonalEntryRow], removedItem: RemovedItem = .download) {
        guard playlist != nil else { return }
        selection.end()
        let tracks = affected.map(\.entry.track)
        let titles = tracks.map(\.title)
        switch action {
        case .addToPlaylist:
            addingTracks = tracks
        case .removeFromPlaylist:
            if let before = playlists.change(.remove(playlistId: id, entryIds: affected.map(\.entry.id))) {
                undoCenter.removed(Removal(item: .track, title: titles.first ?? "", count: UInt32(clamping: titles.count)),
                                   undo: .playlists(before: before, reopen: nil))
            }
        case .playNext, .addToQueue:
            addToUpNext(action, items: tracks.map(\.queueItem), player: player, undoCenter: undoCenter)
        default:
            performLibraryAction(action, release: nil, tracks: tracks, titles: titles, unit: .track,
                                 library: library, downloads: downloads, undoCenter: undoCenter, removedItem: removedItem)
        }
    }
}

private struct PersonalEntryRow: Identifiable, Sendable {
    let entry: PersonalPlaylistEntry
    var id: String { entry.id }
}

private struct PersonalSelectionBar: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    let selected: [PersonalEntryRow]
    let perform: (MoreAction) -> Void
    let done: () -> Void

    var body: some View {
        let tracks = selected.map(\.entry.track)
        SelectionBar(count: selected.count, unit: .track, removal: .fromPlaylist,
                     canAdd: tracks.contains { !library.contains(trackGuid: $0.trackGuid) },
                     canRemove: !selected.isEmpty,
                     canDownload: tracks.contains { downloads.canDownload($0) },
                     canRemoveDownload: tracks.contains { downloads.hasDownload($0.trackGuid) },
                     download: { perform(.download) },
                     removeDownload: { perform(.removeDownload) },
                     done: done,
                     add: { perform(.addToLibrary) },
                     remove: { perform(.removeFromPlaylist) })
    }
}

private struct PersonalTrackRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @State private var showingMore = false
    let row: PersonalEntryRow
    let entries: [PersonalPlaylistEntry]
    let selecting: Bool
    let selected: Bool
    let play: () -> Void
    let perform: (MoreAction) -> Void
    let canMove: Bool
    let move: (IndexSet, Int) -> Void

    var body: some View {
        let track = row.entry.track
        let state = downloads.state(trackGuid: track.trackGuid, library: library)
        let subject = track.informationSubject
        let block = playBlock(isExplicit: track.isExplicit)
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            playBlock: block, place: .playlist, state: state, selecting: selecting, playable: true, privateFeed: track.isPrivate, hasGuids: subject != nil
        ), language: appLanguage)
        Group {
            if canMove {
                ReorderRow { label(showsMore: !actions.menu.isEmpty, block: block) }
            } else { label(showsMore: !actions.menu.isEmpty, block: block) }
        }
        .grayRow(block != nil)
        .libraryRowFailure(anchorID: row.id)
        .trackRowActions(actions, title: track.title, isPresented: $showingMore, reportSubject: track.reportSubject,
                         informationSubject: subject, isPrivate: track.isPrivate) { action in
            if action == .copyRssUrl {
                UIPasteboard.general.string = LibraryMoreItem(track: track, anchorID: row.id).copyURL
            } else if let mapped = MoreAction(action) {
                perform(mapped)
            }
        }
    }

    private var index: Int? { entries.firstIndex { $0.id == row.entry.id } }

    private func label(showsMore: Bool, block: PlayBlock?) -> some View {
        HStack {
            Button(action: play) {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    TrackRowLabel(feedGuid: row.entry.track.feedGuid, trackGuid: row.entry.track.trackGuid,
                                  title: row.entry.track.title, isExplicit: row.entry.track.isExplicit,
                                  lines: row.entry.track.rowLines(in: .playlistPage), cover: row.entry.track.cover,
                                  layout: row.entry.track.rowLayout(in: .playlistPage),
                                  isPrivate: row.entry.track.isPrivate,
                                  addTarget: .tracks(tracks: [row.entry.track]), anchorID: row.id,
                                  more: { showingMore = true }, selecting: selecting)
                }
            }
            .buttonStyle(.plain)
            .blockedValue(block)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityActions {
                if canMove {
                    Button("Move Up") {
                        if let index, index > 0 { move(IndexSet(integer: index), index - 1) }
                    }
                    Button("Move Down") {
                        if let index, index + 1 < entries.count { move(IndexSet(integer: index), index + 2) }
                    }
                }
            }
            if showsMore { MoreButton { showingMore = true } }
        }
    }
}
#endif
