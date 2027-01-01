#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct PlaylistsView: View {
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var follows: FollowsModel
    @State private var creating = false
    @EnvironmentObject private var library: LibraryModel
    @State private var sort = ListPreferences().sort(for: .playlists)
    @State private var view = ListPreferences().view(for: .playlists)
    private let preferences = ListPreferences()

    private struct Request: Equatable {
        let follows: [Follow]
        let filter: ListFilter
        let appliesToPublicPlaylists: Bool
    }

    var body: some View {
        let model = playlistsSections(playlists: playlists.snapshot(), library: library.contents, sort: sort)
        let personal = PersonalPlaylistsContent(rows: model.personal, sort: sort, view: view,
                                                create: { creating = true })
        let curators = followedSections(model.curators, section: .curators, key: "curators")
        let publicLists = followedSections(model.publicRows, section: .publicList, key: "public")
        let rowCount = model.personal.count + model.curators.count + model.publicRows.count
        let state = LibraryMenuState(sort: sort, show: .allReleases, layout: view.listLayout,
                                     rowCount: UInt32(clamping: rowCount),
                                     selectableCount: 0, selecting: false)
        let menu = libraryListMenu(list: .playlists, state: state, language: appLanguage)
        return List {
            ForEach(model.sections, id: \.self) { section in
                switch section {
                case .yours:
                    personal
                case .curators:
                    curators
                case .publicList:
                    if let line = FilterStateText.line(library.contents.publicFilter) {
                        Text(line).foregroundStyle(.textMuted)
                    }
                    publicLists
                }
            }
        }
        .earlyCoverList(model.sections.flatMap { section in
            switch section {
            case .yours: personal.earlyRows
            case .curators: curators.earlyRows
            case .publicList: publicLists.earlyRows
            }
        })
        .task(id: Request(follows: follows.list, filter: SavedCatalogFilter.shared.filter,
                          appliesToPublicPlaylists: SavedCatalogFilter.shared.appliesToPublicPlaylists)) {
            await follows.load()
            guard !Task.isCancelled else { return }
            await readPublicData()
        }
        .refreshable {
            await library.refreshPrivateFeeds()
            await readPublicData()
        }
        .onAppear { library.send(.sort(list: .playlists, sort: sort)) }
        .sheet(isPresented: $creating) {
            NewPlaylistSheet(tracks: [], selected: 0) {}
        }
        .toolbar {
            if let menu {
                ToolbarItem(placement: .topBarTrailing) {
                    CrateListMenu(menu: menu) { choice in
                        switch choice {
                        case .sort(let value): sort = value
                        case .view(let layout): view = layout.listView
                        default: break
                        }
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sort) { _, value in
            preferences.setSort(value, for: .playlists)
            library.send(.sort(list: .playlists, sort: value))
        }
        .onChange(of: view) { _, value in
            preferences.setView(value, for: .playlists)
        }
    }

    private func followedSections(_ rows: [LibraryFollowRow], section: PlaylistsSection, key: String)
        -> LibraryListSections<LibraryFollowRow, FollowListRow> {
        LibraryListSections(rows: rows, sort: sort, view: view, heading: playlistsSectionTitle(section: section, language: appLanguage),
                            keepsOrder: true, earlySection: key,
                            artwork: { EntityCoverArtwork(cover: Cover($0.artworkUrl, source: .index)) }) { row in
            FollowListRow(row: row, view: view)
        }
    }

    private func readPublicData() async {
        guard let view = await follows.client.openNodeOptions(), !Task.isCancelled else { return }
        library.send(.nodeOptions(options: view.options ?? MusicIndexClient.defaultNodeOptions))
        // This function starts each request of the public playlists, so each new model gets the toggle here.
        library.send(.publicPlaylistsFilter(on: SavedCatalogFilter.shared.appliesToPublicPlaylists))
        library.send(.readPublicData(nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970)))
    }


}

@MainActor
private struct PersonalPlaylistsContent: View {
    let rows: [PersonalPlaylist]
    let sort: ListSort
    let view: ListView
    let create: () -> Void
    @EnvironmentObject private var playlists: PersonalPlaylistsModel

    var earlyRows: [EarlyCoverRow] { sections.earlyRows }

    var body: some View {
        if let error = playlists.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
        sections
    }

    private var sections: LibraryListSections<PersonalListRow, some View> {
        LibraryListSections(rows: rows.map { PersonalListRow(playlist: $0) }, sort: sort, view: view,
                            heading: playlistsSectionTitle(section: .yours, language: appLanguage), headingActionTitle: appText("+ New"),
                            headingAction: create, emptyText: appText("Make a playlist with + New."), rowsAreSorted: true,
                            earlySection: "personal", artwork: { EntityArtworkInput.personalPlaylist($0.playlist).resolve() }) { row in
            PersonalPlaylistRow(playlist: row.playlist, view: view)
        }
    }
}

@MainActor
private struct PersonalPlaylistRow: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    let playlist: PersonalPlaylist
    let view: ListView
    @State private var showingMore = false

    var body: some View {
        let isTile = view == .tiles
        LibraryRouteLink(route: BrowserRoute.personalPlaylist(id: playlist.id, name: playlist.name), view: view,
                         longPress: { showingMore = true }) {
            LibraryItemLabel(title: playlist.name, isExplicit: false,
                             lines: playlist.rowLines(), cover: nil, color: ColorTokens.playlist,
                             view: view, subtitleSymbol: "lock.fill",
                             entityArtwork: EntityArtworkInput.personalPlaylist(playlist).resolve())
        }
        .buttonStyle(.plain)
        // ADR 0044 item 13: a tile has no slide action, and its menu has the same action.
        .swipeActions { if !isTile { deleteButton } }
        .confirmationDialog(playlist.name, isPresented: $showingMore, titleVisibility: .visible) {
            deleteButton
            Button("Cancel", role: .cancel) { undoCenter.action() }
        }
        .accessibilityActions { if isTile { deleteButton } }
    }

    private var deleteButton: some View {
        Button("Delete Playlist", role: .destructive) {
            if let before = playlists.change(.delete(playlistId: playlist.id)) {
                undoCenter.removed(Removal(item: .playlist, title: playlist.name, count: 1),
                                   undo: .playlists(before: before, reopen: nil))
            }
        }
    }
}

private struct PersonalListRow: ListSortable, Identifiable, Sendable {
    let playlist: PersonalPlaylist
    var id: String { playlist.id }
    var sortName: String { playlist.name }
    var sortDateForDisplay: Date? { Date(timeIntervalSince1970: Double(playlist.created)) }
}
#endif
