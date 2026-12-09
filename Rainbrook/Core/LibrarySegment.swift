import Foundation

/// ADR 0046 item 6: the segments of the Library.
public enum LibrarySegment: String, CaseIterable, Sendable {
    case releases, artists, tracks, playlists

    public static let ordered: [LibrarySegment] = [.releases, .artists, .tracks, .playlists]
    public static let initial = LibrarySegment.releases

    public var title: String {
        switch self {
        case .releases: "Releases"
        case .artists: "Artists"
        case .tracks: "Tracks"
        case .playlists: "Playlists"
        }
    }

    public var list: ListID {
        switch self {
        case .releases: .releases
        case .artists: .artists
        case .tracks: .tracks
        case .playlists: .playlists
        }
    }
}
