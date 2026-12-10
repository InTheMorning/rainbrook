import Foundation
import MusicIndexFFI

public enum LibraryPresentation {
    public static func mergeSections(before: [LibrarySection], current: [LibrarySection]) -> [LibrarySection] {
        var result = current
        var preceding: String?
        for section in before {
            if let index = result.firstIndex(where: { $0.letter == section.letter }) {
                var ids = Set(result[index].ids)
                result[index].ids += section.ids.filter { ids.insert($0).inserted }
            } else {
                let index = preceding.flatMap { letter in result.firstIndex { $0.letter == letter }.map { $0 + 1 } } ?? 0
                result.insert(section, at: index)
            }
            preceding = section.letter
        }
        return result
    }
    /// ADR 0046 item 13: filters releases without changing their sequence.
    public static func releases(
        _ releases: [LibraryRelease], show: ReleaseShow, state: (LibraryRelease) -> LibraryItemState
    ) -> [LibraryRelease] {
        releases.filter { release in
            switch show {
            case .all: return true
            case .privateOnly: return release.isPrivate
            case .downloadedOnly:
                switch state(release) {
                case .downloaded, .partly: return true
                default: return false
                }
            }
        }
    }

    /// ADR 0045 item 14: an added release must show with its message and Undo. When the filter hides the release,
    /// the filter changes to all releases.
    public static func show(_ show: ReleaseShow, keeping anchorID: String?, shownIDs: [String]) -> ReleaseShow {
        guard let anchorID, !shownIDs.contains(anchorID) else { return show }
        return .all
    }

}

extension PersonalPlaylist: ListSortable {
    public var sortName: String { name }
    public var sortDateForDisplay: Date? { created }
}

public func personalPlaylistRows(_ playlists: PersonalPlaylists, sort: ListSort) -> [PersonalPlaylist] {
    ListOrder.sorted(playlists.playlists, by: sort)
}

extension MusicIndexFFI.LibraryList {
    public static var ordered: [Self] { [.releases, .artists, .tracks, .playlists] }
    public static var initial: Self { .releases }
    public var title: String { list.title }
    public var list: ListID {
        switch self {
        case .releases: .releases
        case .artists: .artists
        case .tracks: .tracks
        case .playlists: .playlists
        }
    }
}
