#if os(iOS)
import SwiftUI
import RainbrookCore

@MainActor
struct NewPlaylistSheet: View {
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @Environment(\.dismiss) private var dismiss
    let tracks: [LibraryTrack]
    let anchorID: String?
    var anchorCreatedPlaylist = false
    let completed: (ActionMessage) -> Void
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
        var id: UUID?
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let message = playlists.change(text: ActionMessageText.createdPlaylist(trimmed), anchorID: anchorID) {
            id = $0.create(name: trimmed, tracks: tracks, now: Date())
        }
        if let message, let id {
            completed(ActionMessage(anchorID: anchorCreatedPlaylist ? id.uuidString : anchorID, text: message.text, undo: message.undo))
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
    let anchorID: String?
    let completed: (ActionMessage) -> Void
    @State private var creating = false
    var body: some View {
        if creating {
            NewPlaylistSheet(tracks: tracks, anchorID: anchorID, completed: completed)
        } else {
            NavigationStack {
                List {
                    Button("New Playlist") { creating = true }.frame(minHeight: 44)
                    ForEach(playlists.contents.playlists) { playlist in
                        Button { add(to: playlist) } label: {
                            LibraryItemLabel(title: playlist.name,
                                             subtitle: ActionMessageText.count(playlist.entries.count, unit: .track),
                                             artworkURL: playlist.entries.first?.track.artworkURL,
                                             typeWord: "", color: ColorTokens.playlist, date: nil, view: .rows)
                        }
                        // Board P4: the title has the primary color, not the tint of the button.
                        .foregroundStyle(.primary)
                    }
                    if let error = playlists.error { Text(error).foregroundStyle(Color(token: ColorTokens.danger)) }
                    Section {} footer: {
                        Text("Your playlists stay on this iPhone. A public playlist is a feed. You follow it, and you cannot change it here.")
                    }
                }
                .navigationTitle("Add to Playlist…")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                }
            }
        }
    }

    private func add(to playlist: PersonalPlaylist) {
        let name = ActionMessageText.name(titles: tracks.map(\.title), unit: .track)
        if let message = playlists.change(text: ActionMessageText.addedToPlaylist(name, playlist: playlist.name),
                                          anchorID: anchorID, update: { $0.add(tracks, to: playlist.id) }) {
            completed(message)
            dismiss()
        }
    }

}
#endif
