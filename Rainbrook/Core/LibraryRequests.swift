import Foundation
import MusicIndexFFI

/// Fetches page data. The binding selects the items of a Library add and the open events of the pages that it reads
/// (musicindex ADR 0149 R-PODSEARCH-5, ADR 0117 R-CORE-1).
extension MusicIndexClient {
    /// The Library saves each track of a release, also an explicit track that the page hides (musicindex ADR 0164
    /// R-EXPLICIT-3 item 10).
    public func libraryItems(for target: LibraryAddTarget) async throws -> LibraryAddItems {
        var page: FeedPageView?
        if let open = try libraryAddPageOpen(target: target) {
            page = try await libraryPage(open: open, explicitItems: .showAll)
        }
        return try libraryAddItems(target: target, page: page)
    }

    public func libraryTracks(for items: [QueueItem]) async throws -> [LibraryTrack] {
        var pages: [FeedPageView] = []
        for open in libraryAddTrackPageOpens(items: items.map(\.feedPageItem)) {
            pages.append(try await libraryPage(open: open, explicitItems: .showAll))
        }
        return try libraryAddTracks(items: items.map(\.feedPageItem), pages: pages)
    }

    /// The tracks of a queue batch. A page that the app cannot read does not stop the other tracks
    /// (musicindex ADR 0171 R-QUEUESELECT-2 item 11). A cancel stops the batch.
    public func libraryBatchTracks(for items: [LibraryBatchItem]) async throws -> LibraryBatchTracks {
        var pages: [FeedPageView] = []
        for open in try libraryBatchPageOpens(items: items) {
            do {
                pages.append(try await libraryPage(open: open, explicitItems: .showAll))
            } catch let error as CancellationError {
                throw error
            } catch {
                try Task.checkCancellation()
            }
        }
        try Task.checkCancellation()
        return try MusicIndexFFI.libraryBatchTracks(items: items, pages: pages)
    }

    public func libraryPage(feedGuid: String, group: MediumGroup, explicitItems: PageExplicitItems) async throws -> FeedPageView {
        try await libraryPage(open: .open(kind: .release, feedGuid: feedGuid, trackGuid: nil, group: group),
                              explicitItems: explicitItems)
    }

    /// Reads the page of an open event until each track request ends.
    public func libraryPage(open: FeedPageEvent, explicitItems: PageExplicitItems) async throws -> FeedPageView {
        let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        return try await runner.resolved(open: open, explicitItems: explicitItems, client: self)
    }
}

extension SearchListRow {
    /// The Library add of a search row, or nil for a row that the Library does not keep. A show and an episode read
    /// their page in the group podcast (musicindex ADR 0149 R-PODSEARCH-1 item 5). The Library keeps a show as a
    /// release (open point 4).
    public var libraryAdd: LibraryAddTarget? {
        switch target {
        case .release(let guid, _):
            trackGuid.map { .track(feedGuid: guid, trackGuid: $0, group: .music) } ?? .releaseFeed(feedGuid: guid, group: .music)
        case .track(let guid, let track, _): .track(feedGuid: guid, trackGuid: track, group: .music)
        case .show(let guid, _): .releaseFeed(feedGuid: guid, group: .podcast)
        case .episode(let guid, let track, _): .track(feedGuid: guid, trackGuid: track, group: .podcast)
        case .playlist, .curator, .artistPublisher, .artistName, .search: nil
        }
    }
}

extension NewRow {
    /// The Library item of a New row, or nil for a playlist row and a curator row.
    public var libraryAdd: LibraryAddTarget? {
        guard case .open(_, let feedGuid, let trackGuid, let group) = pageOpen else { return nil }
        switch kind {
        case .release: return .releaseFeed(feedGuid: feedGuid, group: group)
        case .track: return trackGuid.map { .track(feedGuid: feedGuid, trackGuid: $0, group: group) }
        case .playlist, .curator: return nil
        }
    }
}

extension BrowserRoute {
    /// The feed GUID that the Library keeps for the page of this route: a release, or a show (musicindex ADR 0149
    /// open point 4). Nil for each other route.
    public var libraryFeedGuid: String? {
        switch self {
        case .release(let guid, _, _): guid
        case .podcast(.show(let guid, _)): guid
        default: nil
        }
    }
}
