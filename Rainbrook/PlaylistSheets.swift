#if os(iOS)
import SwiftUI
import RainbrookCore

@MainActor
struct NewPlaylistSheet: View {
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @Environment(\.dismiss) private var dismiss
    let tracks: [LibraryTrack]
    let completed: () -> Void
    @State private var name = ""

    var body: some View {
        NavigationStack {
            PlaylistNameForm(name: $name, error: playlists.error)
                .navigationTitle("New Playlist")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Create", action: create)
                            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
        }
    }

    private func create() {
        if playlists.create(name: name, tracks: tracks) {
            completed()
            dismiss()
        }
    }
}

private struct PlaylistNameForm: View {
    @Binding var name: String
    let error: String?

    var body: some View {
        Form {
            TextField("Name", text: $name)
            if let error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
        }
        .keyboardDismissal(.screen)
    }
}

@MainActor
struct AddToPlaylistSheet: View {
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @Environment(\.dismiss) private var dismiss
    let tracks: [LibraryTrack]
    let completed: () -> Void
    @State private var creating = false
    var body: some View {
        if creating {
            NewPlaylistSheet(tracks: tracks, completed: completed)
        } else {
            NavigationStack {
                List {
                    Button("New Playlist") { creating = true }.frame(minHeight: 44)
                    ForEach(playlists.contents.playlists) { playlist in
                        Button { add(to: playlist) } label: {
                            LibraryItemLabel(title: playlist.name, isExplicit: false,
                                             subtitle: ActionMessageText.count(playlist.entries.count, unit: .track),
                                             cover: playlist.entries.first?.track.cover,
                                             typeWord: "", color: ColorTokens.playlist, date: nil, view: .rows)
                        }
                        // Board P4: the title has the primary color, not the tint of the button.
                        .foregroundStyle(.primary)
                        .earlyCoverRow(playlist.id)
                    }
                    if let error = playlists.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                    Section {} footer: {
                        Text("Your playlists stay on this iPhone. A public playlist is a feed. You follow it, and you cannot change it here.")
                    }
                }
                .earlyCoverList(EarlyCoverRow.rows(playlists.contents.playlists, id: \.id) {
                    $0.entries.first?.track.cover
                })
                .navigationTitle("Add to Playlist…")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            }
        }
    }

    private func add(to playlist: PersonalPlaylist) {
        if playlists.add(tracks, to: playlist.id) {
            completed()
            dismiss()
        }
    }

}
#endif
