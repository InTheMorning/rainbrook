import Foundation

/// ADR 0046 items 17 to 19: the sections use the sequence of the existing list models.
public struct PlaylistsSections: Sendable {
    public enum Section: CaseIterable, Sendable {
        case yours, curators, publicList

        public var title: String {
            switch self {
            case .yours: "Your playlists"
            case .curators: "Curators you follow"
            case .publicList: "Public playlists"
            }
        }
    }

    public let personal: [PersonalPlaylist]
    public let curators: [LibraryLists.FollowRow]
    public let publicRows: [LibraryLists.FollowRow]

    public init(personal: PersonalPlaylists, follows: FollowList, sort: ListSort,
                data: LibraryLists.PublicData? = nil) {
        self.personal = LibraryLists.personal(personal, sort: sort)
        let rows = LibraryLists.publicRows(follows, sort: sort, data: data)
        curators = rows.filter { $0.follow.kind == .curator }
        publicRows = rows.filter { $0.follow.kind == .playlist }
    }

    public var sections: [Section] {
        [.yours] + (curators.isEmpty ? [] : [.curators]) + (publicRows.isEmpty ? [] : [.publicList])
    }
}
