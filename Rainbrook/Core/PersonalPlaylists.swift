import Foundation
import MusicIndexFFI

extension PersonalPlaylist: Identifiable {}
extension PersonalPlaylistEntry: Identifiable {}

extension PlaylistsView {
    public func playlist(id: String) -> PersonalPlaylist? {
        playlists.first { $0.id == id }
    }
}

public typealias PersonalPlaylistStore = JSONFileStore<Data>

extension PersonalPlaylistStore {
    public static var standardPlaylists: PersonalPlaylistStore {
        .standard(name: "playlists.json", empty: Data())
    }
}

// Undo keeps the same snapshot until the pending undo ends.
extension PlaylistsSnapshot: Equatable {
    public static func == (lhs: PlaylistsSnapshot, rhs: PlaylistsSnapshot) -> Bool { lhs === rhs }
}
