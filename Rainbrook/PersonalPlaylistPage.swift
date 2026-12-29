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
    @State private var selection = ListSelection()
    @State private var addingTracks: [LibraryTrack]?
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

    private var actions: PageActions {
        let tracks: [String?] = rows.map { $0.entry.track.trackGuid }
        let states = pageDownloads(trackGuids: tracks, trackCount: tracks.count) {
            downloads.state(trackGuid: $0, library: library)
        }
        return pageActions(kind: .personalPlaylist, canPlay: !tracks.isEmpty, hasFunding: false, hasInformation: false,
                           trackCount: UInt32(clamping: tracks.count), downloads: states, privateFeed: false, language: appLanguage)
    }

    var body: some View {
        let actions = actions
        List {
            if let playlist {
                PageHeaderView(kind: .personalPlaylist, title: playlist.name, isExplicit: false, subtitle: nil,
                               cover: nil, entityArtwork: EntityArtworkInput.personalPlaylist(playlist).resolve(),
                               covers: rows.compactMap { $0.entry.track.cover },
                               metadata: PageHeaderText.metadata(playlistMetadataLine(updated: nil, language: appLanguage)),
                               titleVisible: $headerTitleVisible) {
                    PageActionRow(playState: actions.play, play: { action in
                        performPagePlay(action, items: rows.map { $0.entry.track.queueItem }, title: playlist.name,
                                        player: player, undoCenter: undoCenter)
                    }, shuffle: {
                        let items = shuffledQueueItems(rows.map { $0.entry.track.queueItem })
                        playPageItems(items, title: playlist.name, player: player, undoCenter: undoCenter)
                    }) { Color.clear }
                }

                if let error = playlists.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                if let error = library.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                tracksSection(playlist)
            } else {
                Text("This playlist was deleted.").foregroundStyle(.secondary)
            }
        }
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
                    PageHeaderMenu(actions: actions, perform: menuAction)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .libraryRowActions(player: player)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if playlist != nil, selection.isActive { selectionBar }
        }
        .sheet(isPresented: Binding(get: { addingTracks != nil }, set: { if !$0 { addingTracks = nil } })) {
            if let addingTracks {
                AddToPlaylistSheet(tracks: addingTracks, selected: addingTracks.count) {}
            }
        }
    }

    private func tracksSection(_ playlist: PersonalPlaylist) -> some View {
        Section {
            ForEach(shownRows) { row in
                PersonalTrackRow(row: row, entries: playlist.entries, selecting: selection.isActive,
                                 selected: selection.selected.contains(row.id),
                                 play: {
                                     if selection.isActive { selection.toggle(row.id, selectable: selectable) }
                                     else if let index = rows.firstIndex(where: { $0.id == row.id }) { play(at: index) }
                                 }, perform: { act($0, on: [row]) }, move: move)
                    .earlyCoverRow(row.id)
                    .moveDisabled(playlist.entries.count < 2)
            }
            .onMove(perform: move)
            if !showsAll, let title = trackSection.showAllTitle {
                Button(title) { showsAll = true }.frame(minHeight: 44)
            }
        } footer: {
            if let total = pageTotalText(durations: rows.map { $0.entry.track.durationSeconds }, language: appLanguage) {
                Text(total).foregroundStyle(.secondary)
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
        case .follow, .report: break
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
                            download: { act(.download, on: selected) },
                            removeDownload: { act(.removeDownload, on: selected) },
                            done: { selection.end() },
                            add: { act(.addToLibrary, on: selected) },
                            remove: { act(.removeFromPlaylist, on: selected) })
    }

    private func play(at index: Int) {
        player.playContext(rows.map { $0.entry.track.queueItem }, at: index, title: playlist?.name ?? name)
    }

    private func move(_ source: IndexSet, _ destination: Int) {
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
    let move: (IndexSet, Int) -> Void

    var body: some View {
        let track = row.entry.track
        let state = downloads.state(trackGuid: track.trackGuid, library: library)
        let subject = track.informationSubject
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            place: .playlist, state: state, selecting: selecting, playable: true, privateFeed: track.isPrivate, hasGuids: subject != nil
        ), language: appLanguage)
        Group {
            if entries.count >= 2 {
                ReorderRow { label(showsMore: !actions.menu.isEmpty) }
            } else { label(showsMore: !actions.menu.isEmpty) }
        }
        .libraryRowFailure(anchorID: row.id)
        .trackRowActions(actions, title: track.title, isPresented: $showingMore, reportSubject: track.reportSubject, informationSubject: subject) { action in
            if action == .copyRssUrl {
                UIPasteboard.general.string = LibraryMoreItem(track: track, anchorID: row.id).copyURL
            } else if let mapped = MoreAction(action) {
                perform(mapped)
            }
        }
    }

    private var index: Int? { entries.firstIndex { $0.id == row.entry.id } }

    private func label(showsMore: Bool) -> some View {
        HStack {
            Button(action: play) {
                HStack {
                    if selecting { SelectionCircle(selected: selected) }
                    TrackRowLabel(trackGuid: row.entry.track.trackGuid, title: row.entry.track.title, isExplicit: row.entry.track.isExplicit,
                                  subtitle: row.entry.track.isPrivate ? (try? privateTrackRow(track: row.entry.track, language: appLanguage).secondLine) ?? "" : row.entry.track.creditLine?.text ?? "", cover: row.entry.track.cover,
                                  duration: row.entry.track.durationSeconds.map(Int.init), layout: .manyReleases,
                                  subtitleIsMuted: !row.entry.track.isPrivate && row.entry.track.creditLine?.fallback == true,
                                  isPrivate: row.entry.track.isPrivate,
                                  addTarget: .tracks(tracks: [row.entry.track]), anchorID: row.id,
                                  more: { showingMore = true }, selecting: selecting)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityActions {
                if entries.count >= 2 {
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
