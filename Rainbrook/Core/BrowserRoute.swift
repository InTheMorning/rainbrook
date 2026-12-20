import Foundation

/// ADR 0037 §The pages: the page that a browser row opens.
public enum BrowserRoute: Hashable, Sendable {
    case search(query: String)
    case artistName(key: String, name: String)
    case artistPublisher(feedGuid: String, name: String)
    case release(feedGuid: String, title: String)
    case privateRelease(feedGuid: String, title: String)
    case libraryShow(LibraryShowRow)
    case playlist(feedGuid: String, title: String)
    case personalPlaylist(id: String, name: String)
    case curator(feedGuid: String, name: String)
    /// A show or an episode in the group podcast. `rowTargetPageOpen` gives its page (musicindex ADR 0149
    /// R-PODSEARCH-1 item 5).
    case podcast(target: SearchListRowTarget)

    /// The page of a feed that the app knows with its medium group: a release in the group music, or a show in the
    /// group podcast (musicindex ADR 0149 R-PODSEARCH-5). A private release has its own route.
    public static func feed(feedGuid: String, title: String, group: MediumGroup) -> BrowserRoute {
        switch group {
        case .music: .release(feedGuid: feedGuid, title: title)
        case .podcast: .podcast(target: .show(feedGuid: feedGuid, title: title))
        }
    }

    /// ADR 0037 §Follows item 3: the type and key of the follow.
    public var follow: Follow? {
        switch self {
        case .artistName(let key, let name): Follow(kind: .artistName, key: key, name: name)
        case .artistPublisher(let key, let name): Follow(kind: .artistPublisher, key: key, name: name)
        case .playlist(let key, let name): Follow(kind: .playlist, key: key, name: name)
        case .curator(let key, let name): Follow(kind: .curator, key: key, name: name)
        case .release, .privateRelease, .libraryShow, .personalPlaylist, .search, .podcast: nil
        }
    }
}
