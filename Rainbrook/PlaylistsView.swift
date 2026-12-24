#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct PlaylistsView: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.openBrowserRoute) private var openRoute
    @State private var creating = false
    @EnvironmentObject private var library: LibraryModel
    @State private var sort = ListPreferences().sort(for: .playlists)
    @State private var view = ListPreferences().view(for: .playlists)
    private let preferences = ListPreferences()

    private struct Request: Equatable {
        let follows: [Follow]
        let filter: String
        let fields: MusicIndexFFI.FilterFields
        let appliesToPublicPlaylists: Bool
    }

    var body: some View {
        let model = playlistsSections(playlists: playlists.snapshot(), library: library.contents, sort: sort)
        let personal = PersonalPlaylistsContent(rows: model.personal, sort: sort, view: view,
                                                create: { creating = true })
        let curators = followedSections(model.curators, section: .curators, key: "curators")
        let publicLists = followedSections(model.publicRows, section: .publicList, key: "public")
        return List {
            ForEach(model.sections, id: \.self) { section in
                switch section {
                case .yours:
                    personal
                case .curators:
                    curators
                case .publicList:
                    if let line = FilterStateText.line(library.contents.publicFilter) {
                        Text(line).foregroundStyle(.secondary)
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
        .task(id: Request(follows: follows.list, filter: SavedCatalogFilter.shared.text, fields: SavedCatalogFilter.shared.fields,
                          appliesToPublicPlaylists: SavedCatalogFilter.shared.appliesToPublicPlaylists)) {
            await follows.load()
            guard !Task.isCancelled else { return }
            await readPublicData()
        }
        .refreshable {
            await library.refreshPrivateFeeds()
            await readPublicData()
        }
        .onChange(of: undoCenter.reopenPlaylist, initial: true) { _, id in
            guard let id, let playlist = playlists.contents.playlist(id: id) else { return }
            undoCenter.reopenPlaylist = nil
            openRoute(.personalPlaylist(id: id, name: playlist.name))
        }
        .onAppear { library.send(.sort(list: .playlists, sort: sort)) }
        .sheet(isPresented: $creating) {
            NewPlaylistSheet(tracks: []) {}
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ListControls(list: .playlists, sort: $sort, view: $view)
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
        let options = await follows.client.readNodeOptions(now: ProcessInfo.processInfo.systemUptime)
        guard !Task.isCancelled else { return }
        library.send(.nodeOptions(options: options))
        // This function starts each request of the public playlists, so each new model gets the toggle here.
        library.send(.publicPlaylistsFilter(on: SavedCatalogFilter.shared.appliesToPublicPlaylists))
        library.send(.readPublicData(nowMs: SearchListRunner.nowMs(), unixSecs: Int64(Date().timeIntervalSince1970)))
    }


}

@MainActor
private struct PersonalPlaylistsContent: View {
    @EnvironmentObject private var undoCenter: UndoCenter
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
            LibraryRouteLink(route: BrowserRoute.personalPlaylist(id: row.playlist.id, name: row.playlist.name), view: view) {
                LibraryItemLabel(title: row.playlist.name,
                                 subtitle: ActionMessageText.count(row.playlist.entries.count, unit: .track) + " · " + appText("on this iPhone"),
                                 cover: nil,
                                 typeWord: appText("Your playlist · on this iPhone"), color: ColorTokens.playlist,
                                 date: Date(timeIntervalSince1970: Double(row.playlist.created)), view: view, subtitleSymbol: "lock.fill",
                                 entityArtwork: EntityArtworkInput.personalPlaylist(row.playlist).resolve())
            }
            .buttonStyle(.plain)
            .swipeActions {
                Button("Delete Playlist", role: .destructive) {
                    if let before = playlists.change(.delete(playlistId: row.playlist.id)) {
                        undoCenter.removed(Removal(item: .playlist, title: row.playlist.name, count: 1),
                                           undo: .playlists(before: before, reopen: nil))
                    }
                }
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
