import Foundation
import MusicIndexFFI

/// Fetches page data. The binding selects the items of a Library add.
extension MusicIndexClient {
    /// `group` is the route group of the page read. Nil is the group music.
    public func libraryItems(for target: LibraryAddTarget, group: MediumGroup? = nil) async throws -> LibraryAddItems {
        let page: FeedPageView?
        switch target {
        case .release, .tracks: page = nil
        case .releaseFeed(let guid): page = try await libraryPage(feedGuid: guid, group: group)
        case .track(let guid, let track): page = try await libraryPage(feedGuid: guid, trackGuid: track, group: group)
        }
        return try libraryAddItems(target: target, page: page)
    }

    public func libraryTracks(for items: [QueueItem]) async throws -> [LibraryTrack] {
        var pages: [FeedPageView] = []
        for item in items where !pages.contains(where: { $0.release?.feedGuid == item.feedGuid }) {
            // musicindex ADR 0149 R-PODSEARCH-5: a queued episode reads its page in the group of the queue item.
            pages.append(try await libraryPage(feedGuid: item.feedGuid, trackGuid: item.trackGuid, group: item.group))
        }
        return try libraryAddTracks(items: items.map(\.feedPageItem), pages: pages)
    }

    public func libraryPage(feedGuid: String, trackGuid: String? = nil, group: MediumGroup? = nil) async throws -> FeedPageView {
        let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        return try await runner.resolved(kind: .release, feedGuid: feedGuid, trackGuid: trackGuid, group: group, client: self)
    }
}

/// A Library add: the target, and the route group of its page read. A show and an episode read their page in the group
/// podcast (musicindex ADR 0149 R-PODSEARCH-1 item 5). The Library keeps a show as a release (open point 4).
public struct LibraryAdd: Equatable, Sendable {
    public let target: LibraryAddTarget
    /// Nil is the group music.
    public let group: MediumGroup?

    public init(_ target: LibraryAddTarget, group: MediumGroup? = nil) {
        self.target = target
        self.group = group
    }
}

extension SearchListRow {
    /// The Library add of a search row, or nil for a row that the Library does not keep.
    public var libraryAdd: LibraryAdd? {
        switch target {
        case .release(let guid, _):
            LibraryAdd(trackGuid.map { .track(feedGuid: guid, trackGuid: $0) } ?? .releaseFeed(feedGuid: guid))
        case .show(let guid, _): LibraryAdd(.releaseFeed(feedGuid: guid), group: .podcast)
        case .episode(let guid, let track, _): LibraryAdd(.track(feedGuid: guid, trackGuid: track), group: .podcast)
        case .playlist, .curator, .artistPublisher, .artistName, .search: nil
        }
    }
}

extension BrowserRoute {
    /// The feed GUID that the Library keeps for the page of this route: a release, or a show (musicindex ADR 0149
    /// open point 4). Nil for each other route.
    public var libraryFeedGuid: String? {
        switch self {
        case .release(let guid, _): guid
        case .podcast(.show(let guid, _)): guid
        default: nil
        }
    }
}
