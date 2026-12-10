import Foundation
import MusicIndexFFI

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
    public let curators: [LibraryFollowRow]
    private let curatorNote: Bool
    private let publicNote: Bool
    public let publicRows: [LibraryFollowRow]

    public init(personal: PersonalPlaylists, library: MusicIndexFFI.LibraryView, sort: ListSort) {
        curatorNote = FilterStateText.line(library.curatorFilter) != nil
        publicNote = FilterStateText.line(library.publicFilter) != nil
        self.personal = personalPlaylistRows(personal, sort: sort)
        curators = library.lists.publicRows.filter { $0.follow.kind == .curator }
        publicRows = library.lists.publicRows.filter { $0.follow.kind == .playlist }
    }

    public var sections: [Section] {
        [.yours] + (curators.isEmpty && !curatorNote ? [] : [.curators]) + (publicRows.isEmpty && !publicNote ? [] : [.publicList])
    }
}
