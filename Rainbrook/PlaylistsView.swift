#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct PlaylistsView: View {
    @Binding var path: [BrowserRoute]
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @State private var selected = ListID.publicPlaylists
    @State private var creating = false
    @State private var publicData: LibraryLists.PublicData?
    @EnvironmentObject private var follows: FollowsModel
    @State private var sort = ListPreferences().sort(for: .publicPlaylists)
    @State private var view = ListPreferences().view(for: .publicPlaylists)
    private let preferences = ListPreferences()

    var body: some View {
        let rows = LibraryLists.publicRows(follows.list, sort: sort, data: publicData)
        VStack(spacing: 0) {
            SegmentedControl(selection: $selected, segments: [(.publicPlaylists, "Public"), (.personalPlaylists, "Personal")])
                .padding(.horizontal)
            List {
                if selected == .personalPlaylists {
                    personal
                } else {
                    if publicData == nil { Section("Public") {} }
                    LibraryListSections(rows: rows.filter { $0.follow.kind == .curator }, sort: sort, view: view,
                                        keepsOrder: publicData != nil) { row in
                        FollowListRow(row: row, view: view)
                    }
                    if rows.contains(where: { $0.follow.kind == .playlist }) {
                        Section("Other playlists") {}
                        LibraryListSections(rows: rows.filter { $0.follow.kind == .playlist }, sort: sort, view: view) { row in
                            FollowListRow(row: row, view: view)
                        }
                    }
                    Section {
                        if rows.isEmpty { Text("Follow a curator or a playlist in Search.").foregroundStyle(.secondary) }
                    } footer: { Text("The curators and the public playlists that you follow.") }
                }
            }
        }
        .task(id: FollowReadID(follows: follows.list.follows, isActive: selected == .publicPlaylists)) {
            guard selected == .publicPlaylists else { return }
            await follows.load()
            guard !Task.isCancelled else { return }
            let loaded = await LibraryLists.PublicData.read(client: follows.client, now: ProcessInfo.processInfo.systemUptime)
            guard !Task.isCancelled else { return }
            publicData = loaded
        }
        .refreshable {
            guard selected == .publicPlaylists else { return }
            publicData = await LibraryLists.PublicData.read(client: follows.client, now: ProcessInfo.processInfo.systemUptime)
        }
        .clearsActionMessage($playlists.message)
        .sheet(isPresented: $creating) {
            NewPlaylistSheet(tracks: [], anchorID: nil, anchorCreatedPlaylist: true) { playlists.message = $0 }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ListControls(list: selected, sort: $sort, view: $view)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selected) { _, value in
            playlists.message = nil
            sort = preferences.sort(for: value)
            view = preferences.view(for: value)
        }
        .onChange(of: sort) { _, value in playlists.message = nil; preferences.setSort(value, for: selected) }
        .onChange(of: view) { _, value in playlists.message = nil; preferences.setView(value, for: selected) }
    }

    private var personal: some View {
        let rows = LibraryLists.personal(playlists.contents, sort: sort).map { PersonalListRow(playlist: $0) }
        let before: [PersonalListRow] = {
            guard let message = playlists.message, case .playlists(let contents, _) = message.undo else { return [] }
            return LibraryLists.personal(contents, sort: sort).map { PersonalListRow(playlist: $0) }
        }()
        return Group {
            Button("New Playlist") { playlists.message = nil; creating = true }.frame(minHeight: 44)
            if let error = playlists.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
            LibraryListSections(rows: rows, sort: sort, view: view, before: before,
                                message: playlists.message, undo: undo) { row in
                NavigationLink(value: BrowserRoute.personalPlaylist(id: row.playlist.id, name: row.playlist.name)) {
                    LibraryItemLabel(title: row.playlist.name,
                                     subtitle: ActionMessageText.count(row.playlist.entries.count, unit: .track),
                                     artworkURL: nil, typeWord: "Personal playlist", color: ColorTokens.playlist,
                                     date: row.playlist.created, view: view)
                }
                .buttonStyle(.plain)
            }
            Section {} footer: {
                Text("Your own playlists. They stay on this iPhone. Use More on a track or a list to add tracks.")
            }
        }
    }

    private func undo(_ message: ActionMessage) {
        guard case .playlists(let before, let reopen) = message.undo, playlists.restore(before) else { return }
        playlists.message = nil
        if let reopen, let playlist = playlists.contents.playlist(id: reopen) {
            path.append(.personalPlaylist(id: reopen, name: playlist.name))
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
