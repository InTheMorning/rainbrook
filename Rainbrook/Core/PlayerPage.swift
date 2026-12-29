import Foundation
import MusicIndexFFI

/// The page of a queue context that only the app can open (musicindex ADR 0173 R-PLAYERLINK-5 item 1). The queue keeps
/// it as JSON text in `QueuePage.app`.
public enum QueueContextPage: Codable, Equatable, Sendable {
    /// Each list of the Library opens the Library screen.
    case library
    case libraryShow(feedGuid: String)
    case personalPlaylist(id: String)
    case privateRelease(feedGuid: String)
    /// The section **Singles** of an artist page or of the page of a name (musicindex ADR 0169 R-SINGLES-6 item 4). A
    /// `SearchListRowTarget` has no section.
    case singlesOfArtist(feedGuid: String)
    case singlesOfName(key: String)

    public var queuePage: QueuePage? {
        guard let bytes = try? JSONEncoder().encode(self) else { return nil }
        return .app(value: String(decoding: bytes, as: UTF8.self))
    }

    /// Nil for a value that this version cannot read. The title then opens no page.
    public init?(value: String) {
        guard let page = try? JSONDecoder().decode(Self.self, from: Data(value.utf8)) else { return nil }
        self = page
    }
}

/// What the title of the top bar of the player opens.
public enum PlayerPage: Equatable, Sendable {
    case route(BrowserRoute)
    case library
    /// The Library has the row of the show, so the page opens with a lookup.
    case libraryShow(feedGuid: String, title: String)
}

extension SourceName {
    /// Nil when the title opens no page. The page of a context has the shown title.
    public var playerPage: PlayerPage? {
        switch page {
        case .target(let target): return .route(target.route)
        case .app(let value):
            switch QueueContextPage(value: value) {
            case .library: return .library
            case .libraryShow(let guid): return .libraryShow(feedGuid: guid, title: title)
            case .personalPlaylist(let id): return .route(.personalPlaylist(id: id, name: title))
            case .privateRelease(let guid): return .route(.privateRelease(feedGuid: guid, title: title))
            case .singlesOfArtist(let guid): return .route(.artistPublisher(feedGuid: guid, name: title, section: .singles))
            case .singlesOfName(let key): return .route(.artistName(key: key, name: title, section: .singles))
            case nil: return nil
            }
        case nil: return nil
        }
    }
}

extension BrowserRoute {
    /// The page that a queue context from this page keeps. A page with one selected track gives the page of its feed.
    public func queuePage(title: String) -> QueuePage? {
        switch self {
        case .search: nil
        case .artistName(let key, let name, _): .target(target: .artistName(artistKey: key, name: name))
        case .artistPublisher(let guid, let name, _): .target(target: .artistPublisher(feedGuid: guid, name: name))
        case .release(let guid, _, _): .target(target: .release(feedGuid: guid, title: title))
        case .playlist(let guid, _): .target(target: .playlist(feedGuid: guid, title: title))
        case .curator(let guid, let name): .target(target: .curator(feedGuid: guid, name: name))
        case .podcast(.show(let guid, _)), .podcast(.episode(let guid, _, _)):
            .target(target: .show(feedGuid: guid, title: title))
        case .podcast(let target): .target(target: target)
        case .libraryShow(let show): QueueContextPage.libraryShow(feedGuid: show.feedGuid).queuePage
        case .personalPlaylist(let id, _): QueueContextPage.personalPlaylist(id: id).queuePage
        case .privateRelease(let guid, _): QueueContextPage.privateRelease(feedGuid: guid).queuePage
        case .singles(let singles):
            switch singles.page.allTarget {
            case .artistPublisher(let guid, _): QueueContextPage.singlesOfArtist(feedGuid: guid).queuePage
            case .artistName(let key, _): QueueContextPage.singlesOfName(key: key).queuePage
            default: .target(target: singles.page.allTarget)
            }
        }
    }
}

extension PlayerLinesInput {
    /// The lines of a queue item. A song of an episode is not the episode, so its title and its artist open no page.
    /// The third line continues to open the show.
    public static func queue(item: QueueItem?, title: String, artist: String?, hasShownSong: Bool, feed: PlayFeed?) -> Self {
        let isSongOfEpisode = hasShownSong && item?.group == .podcast
        return PlayerLinesInput(
            song: playerSongFeed(queue: item, payload: nil), title: item?.title ?? title,
            artistText: isSongOfEpisode ? "" : artist ?? "", isLiveStream: false, feed: feed,
            trackGuid: hasShownSong ? nil : playerSongTrack(queue: item, payload: nil)
        )
    }
}
