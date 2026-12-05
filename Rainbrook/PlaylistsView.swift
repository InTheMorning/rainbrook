#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct PlaylistsView: View {
    @EnvironmentObject private var follows: FollowsModel
    @State private var sort = ListPreferences().sort(for: .publicPlaylists)
    @State private var view = ListPreferences().view(for: .publicPlaylists)
    private let preferences = ListPreferences()

    var body: some View {
        let rows = LibraryLists.publicRows(follows.list, sort: sort)
        List {
            Section("Public") {}
            LibraryListSections(rows: rows.filter { $0.follow.kind == .curator }, sort: sort, view: view) { row in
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
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ListControls(list: .publicPlaylists, sort: $sort, view: $view)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sort) { _, value in preferences.setSort(value, for: .publicPlaylists) }
        .onChange(of: view) { _, value in preferences.setView(value, for: .publicPlaylists) }
    }
}
#endif
