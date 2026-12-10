import Foundation
import MusicIndexFFI

/// Fetches page data. The binding selects the items of a Library add.
extension MusicIndexClient {
    public func libraryItems(for target: LibraryAddTarget) async throws -> LibraryAddItems {
        let page: FeedPageView?
        switch target {
        case .release, .tracks: page = nil
        case .releaseFeed(let guid): page = try await libraryPage(feedGuid: guid)
        case .track(let guid, let track): page = try await libraryPage(feedGuid: guid, trackGuid: track)
        }
        return try libraryAddItems(target: target, page: page)
    }

    public func libraryTracks(for items: [QueueItem]) async throws -> [LibraryTrack] {
        var pages: [FeedPageView] = []
        for item in items where !pages.contains(where: { $0.release?.feedGuid == item.feedGuid }) {
            pages.append(try await libraryPage(feedGuid: item.feedGuid, trackGuid: item.trackGuid))
        }
        return try libraryAddTracks(items: items.map(\.feedPageItem), pages: pages)
    }

    public func libraryPage(feedGuid: String, trackGuid: String? = nil) async throws -> FeedPageView {
        let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        return try await runner.resolved(kind: .release, feedGuid: feedGuid, trackGuid: trackGuid, client: self)
    }
}
