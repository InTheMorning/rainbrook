import Foundation

/// ADR 0044 items 5 to 14: the rows of the Library and Public lists.
public enum LibraryLists {
    public struct FollowRow: ListSortable, Identifiable, Sendable {
        public var id: String { "\(follow.kind.rawValue):\(follow.key)" }
        public let follow: Follow
        public var sortName: String { follow.name }
        public var sortDate: Date? { nil }
        public var route: BrowserRoute {
            switch follow.kind {
            case .artistName: .artistName(key: follow.key, name: follow.name)
            case .artistPublisher: .artistPublisher(feedGuid: follow.key, name: follow.name)
            case .playlist: .playlist(feedGuid: follow.key, title: follow.name)
            case .curator: .curator(feedGuid: follow.key, name: follow.name)
            }
        }
    }

    /// ADR 0044 items 10 and 37: the sorted rows of Personal.
    public static func personal(_ playlists: PersonalPlaylists, sort: ListSort) -> [PersonalPlaylist] {
        ListOrder.sorted(playlists.playlists, by: sort)
    }

    public static func releases(_ contents: LibraryContents, sort: ListSort) -> [LibraryRelease] {
        ListOrder.sorted(contents.releases, by: sort)
    }

    public static func tracks(_ contents: LibraryContents, sort: ListSort) -> [LibraryTrack] {
        ListOrder.sorted(contents.allTracks, by: sort)
    }

    public static func artists(_ follows: FollowList, sort: ListSort) -> [FollowRow] {
        ListOrder.sorted(follows.follows.filter {
            $0.kind == .artistName || $0.kind == .artistPublisher
        }.map { FollowRow(follow: $0) }, by: sort)
    }

    public static func publicRows(_ follows: FollowList, sort: ListSort) -> [FollowRow] {
        [.curator, .playlist].flatMap { kind in
            ListOrder.sorted(follows.follows.filter { $0.kind == kind }.map { FollowRow(follow: $0) }, by: sort)
        }
    }
}

extension PersonalPlaylist: ListSortable {
    public var sortName: String { name }
    public var sortDate: Date? { created }
}
