import MusicIndexFFI

/// The index reads of the feeds of the plays. The boost record (musicindex ADR 0146 R-BOOSTSONG-3 item 2) and the
/// player lines (musicindex ADR 0173 R-PLAYERLINK-4) use one read for each feed.
@MainActor
public final class IndexFeedReads {
    private var reads: [PlayerSongFeed: Task<PlayFeed?, Never>] = [:]
    /// The number of the index node. A read of an earlier node does not change the kept reads.
    private var node = 0
    private let read: FeedOfPlay.Read

    public init(read: @escaping FeedOfPlay.Read) { self.read = read }

    /// Gives the feed, or nil. A failed read is not kept, so the next call reads the feed again.
    public func feed(_ source: PlayerSongFeed) async -> PlayFeed? { await start(source).value }

    /// Starts the read of a feed, or gives the kept read.
    @discardableResult
    public func start(_ source: PlayerSongFeed) -> Task<PlayFeed?, Never> {
        if let existing = reads[source] { return existing }
        let task = Task { [weak self, read, node] in
            let feed = await read(source)
            if feed == nil, let self, self.node == node { self.reads[source] = nil }
            return feed
        }
        reads[source] = task
        return task
    }

    /// The index node changed, so each feed is read again.
    public func nodeChanged() {
        node += 1
        reads = [:]
    }
}
