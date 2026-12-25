import Foundation
import MusicIndexFFI

/// ADR 0057 §The pages: the page that a browser row opens.
public enum BrowserRoute: Hashable, Sendable {
    case search(query: String)
    case artistName(key: String, name: String, section: ReleaseSectionKind? = nil)
    case artistPublisher(feedGuid: String, name: String, section: ReleaseSectionKind? = nil)
    case singles(SinglesRoute)
    case release(feedGuid: String, title: String, trackGuid: String? = nil)
    case privateRelease(feedGuid: String, title: String)
    case libraryShow(LibraryShowRow)
    case playlist(feedGuid: String, title: String)
    case personalPlaylist(id: String, name: String)
    case curator(feedGuid: String, name: String)
    /// A show or an episode in the group podcast. `rowTargetPageOpen` gives its page (musicindex ADR 0149
    /// R-PODSEARCH-1 item 5).
    case podcast(target: SearchListRowTarget)

    public init?(pageOpen: FeedPageEvent, title: String) {
        guard case .open(let kind, let guid, let trackGuid, let group) = pageOpen else { return nil }
        switch kind {
        case .release:
            if group == .podcast {
                if let trackGuid {
                    self = .podcast(target: .episode(feedGuid: guid, trackGuid: trackGuid, title: title))
                } else {
                    self = .podcast(target: .show(feedGuid: guid, title: title))
                }
            } else {
                self = .release(feedGuid: guid, title: title, trackGuid: trackGuid)
            }
        case .publicPlaylist: self = .playlist(feedGuid: guid, title: title)
        case .artistPublisher: self = .artistPublisher(feedGuid: guid, name: title)
        case .curator: self = .curator(feedGuid: guid, name: title)
        }
    }

    /// The page of a feed that the app knows with its medium group: a release in the group music, or a show in the
    /// group podcast (musicindex ADR 0149 R-PODSEARCH-5). A private release has its own route.
    public static func feed(feedGuid: String, title: String, group: MediumGroup) -> BrowserRoute {
        switch group {
        case .music: .release(feedGuid: feedGuid, title: title)
        case .podcast: .podcast(target: .show(feedGuid: feedGuid, title: title))
        }
    }

    /// ADR 0057 §Follows item 3: the type and key of the follow.
    public var follow: Follow? {
        switch self {
        case .artistName(let key, let name, _): Follow(kind: .artistName, key: key, name: name)
        case .artistPublisher(let key, let name, _): Follow(kind: .artistPublisher, key: key, name: name)
        case .playlist(let key, let name): Follow(kind: .playlist, key: key, name: name)
        case .curator(let key, let name): Follow(kind: .curator, key: key, name: name)
        case .release, .privateRelease, .libraryShow, .personalPlaylist, .search, .podcast, .singles: nil
        }
    }
}

public struct SinglesRoute: Hashable, Sendable {
    public let groupID: String
    public let page: SinglesPage
    public let runner: ListRunner<RecentFeedsList>

    public init(groupID: String, page: SinglesPage, runner: ListRunner<RecentFeedsList>) {
        self.groupID = groupID
        self.page = page
        self.runner = runner
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.groupID == rhs.groupID && lhs.page == rhs.page
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(groupID)
        hasher.combine(page)
    }

    public var allRoute: BrowserRoute {
        switch page.allTarget {
        case .artistPublisher(let guid, let name): .artistPublisher(feedGuid: guid, name: name, section: .singles)
        case .artistName(let key, let name): .artistName(key: key, name: name, section: .singles)
        default: page.allTarget.route
        }
    }
}
