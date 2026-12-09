#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct PlaylistsView: View {
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.openBrowserRoute) private var openRoute
    @State private var creating = false
    @State private var publicData: LibraryLists.PublicData?
    @State private var sort = ListPreferences().sort(for: .playlists)
    @State private var view = ListPreferences().view(for: .playlists)
    private let preferences = ListPreferences()

    private struct Request: Equatable {
        let follows: [Follow]
        let filter: String
        let fields: MusicIndexFFI.FilterFields
    }

    var body: some View {
        let publicData = publicData?.matching(SavedCatalogFilter.shared.filter)
        let model = PlaylistsSections(personal: playlists.contents, follows: follows.list, sort: sort, data: publicData)
        List {
            ForEach(model.sections, id: \.self) { section in
                switch section {
                case .yours:
                    PersonalPlaylistsContent(rows: model.personal, sort: sort, view: view, undo: undo,
                                             create: { playlists.message = nil; creating = true })
                case .curators:
                    if let state = publicData?.curatorFilter, let line = FilterStateText.line(state) {
                        Text(line).foregroundStyle(.secondary)
                    }
                    LibraryListSections(rows: model.curators, sort: sort, view: view, heading: section.title,
                                        keepsOrder: publicData != nil) { row in
                        FollowListRow(row: row, view: view)
                    }
                case .publicList:
                    if let state = publicData?.filter, let line = FilterStateText.line(state) {
                        Text(line).foregroundStyle(.secondary)
                    }
                    LibraryListSections(rows: model.publicRows, sort: sort, view: view, heading: section.title, keepsOrder: true) { row in
                        FollowListRow(row: row, view: view)
                    }
                }
            }
        }
        .task(id: Request(follows: follows.list.follows, filter: SavedCatalogFilter.shared.text, fields: SavedCatalogFilter.shared.fields)) {
            await follows.load()
            guard !Task.isCancelled else { return }
            let loaded = await LibraryLists.PublicData.read(client: follows.client, now: ProcessInfo.processInfo.systemUptime)
            guard !Task.isCancelled else { return }
            self.publicData = loaded?.matching(SavedCatalogFilter.shared.filter)
        }
        .refreshable {
            let loaded = await LibraryLists.PublicData.read(client: follows.client, now: ProcessInfo.processInfo.systemUptime)
            guard !Task.isCancelled else { return }
            self.publicData = loaded?.matching(SavedCatalogFilter.shared.filter)
        }
        .clearsActionMessage($playlists.message)
        .sheet(isPresented: $creating) {
            NewPlaylistSheet(tracks: [], anchorID: nil, anchorCreatedPlaylist: true) { playlists.message = $0 }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ListControls(list: .playlists, sort: $sort, view: $view)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sort) { _, value in
            playlists.message = nil
            preferences.setSort(value, for: .playlists)
        }
        .onChange(of: view) { _, value in
            playlists.message = nil
            preferences.setView(value, for: .playlists)
        }
    }

    private func undo(_ message: ActionMessage) {
        guard case .playlists(let before, let reopen) = message.undo, playlists.restore(before) else { return }
        playlists.message = nil
        if let reopen, let playlist = playlists.contents.playlist(id: reopen) {
            openRoute(.personalPlaylist(id: reopen, name: playlist.name))
        }
    }
}

@MainActor
private struct PersonalPlaylistsContent: View {
    let rows: [PersonalPlaylist]
    let sort: ListSort
    let view: ListView
    let undo: (ActionMessage) -> Void
    let create: () -> Void
    @EnvironmentObject private var playlists: PersonalPlaylistsModel

    var body: some View {
        let before: [PersonalListRow] = {
            guard let message = playlists.message, case .playlists(let contents, _) = message.undo else { return [] }
            return LibraryLists.personal(contents, sort: sort).map { PersonalListRow(playlist: $0) }
        }()
        if let error = playlists.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
        LibraryListSections(rows: rows.map { PersonalListRow(playlist: $0) }, sort: sort, view: view,
                            heading: PlaylistsSections.Section.yours.title, headingActionTitle: "+ New",
                            headingAction: create, emptyText: "Make a playlist with + New.",
                            before: before, message: playlists.message, undo: undo) { row in
            LibraryRouteLink(route: BrowserRoute.personalPlaylist(id: row.playlist.id, name: row.playlist.name), view: view) {
                LibraryItemLabel(title: row.playlist.name,
                                 subtitle: ActionMessageText.count(row.playlist.entries.count, unit: .track) + " · on this iPhone",
                                 artworkURL: row.playlist.entries.first?.track.artworkURL,
                                 typeWord: "Your playlist · on this iPhone", color: ColorTokens.playlist,
                                 date: row.playlist.created, view: view, subtitleSymbol: "lock.fill")
            }
            .buttonStyle(.plain)
        }
    }
}

private struct PersonalListRow: ListSortable, Identifiable, Sendable {
    let playlist: PersonalPlaylist
    var id: String { playlist.id.uuidString }
    var sortName: String { playlist.name }
    var sortDate: Date? { playlist.created }
}
#endif
