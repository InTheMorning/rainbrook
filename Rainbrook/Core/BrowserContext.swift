import Foundation
import MusicIndexFFI

/// The rows and playable items of an album or playlist. ADR 0037 §The sources of a context.
public struct BrowserContext: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case album, playlist }

    /// One track or playlist entry in feed order. ADR 0037 §The sources of a context items 1 and 2.
    public struct Row: Equatable, Sendable, Identifiable {
        public let id: Int
        public let title: String
        public let artist: String?
        public let durationSeconds: Double?
        public let imageURL: URL?
        /// Nil when the track is not resolved or has no valid enclosure URL. ADR 0037 §The sources of a context item 3.
        public let item: QueueItem?
        /// The position of `item` in `items`.
        public let contextIndex: Int?
    }

    public struct Release: Equatable, Sendable {
        public let title: String
        public let artist: String
        public let typeWord: String
        public let date: Date?
        public let artworkURL: URL?
        public let artistInputs: LibraryArtistInputs
        /// The stated kind and the track count of the feed. The Library keeps them for its type word.
        public let releaseKind: String?
        public let trackCount: Int?

        public init(feed: FeedResponse) {
            artistInputs = LibraryArtistInputs(feed: feed)
            title = feed.title
            artist = feed.releaseArtist ?? ""
            // An empty text: the release has no type word (musicindex ADR 0080 R-WORD-1 item 7).
            releaseKind = feed.releaseKind
            trackCount = feed.tracks?.count
            typeWord = PageHeader.typeWord(kind: .release, releaseKind: releaseKind, trackCount: trackCount) ?? ""
            date = feed.releaseDate.map { Date(timeIntervalSince1970: Double($0)) }
            artworkURL = feed.imageURL.flatMap(URL.init(string:))
        }
    }

    public let fundingLinks: [RelaySupportLink]
    public let subtitle: PageHeader.Subtitle?
    public let imageURL: URL?
    public let releaseKind: String?
    /// The track count of the feed, for the type word of the header.
    public let trackCount: Int?
    public let release: Release?
    public let kind: Kind
    public let rows: [Row]
    /// The playable queue items in feed order. ADR 0034 §The parts of the queue item 1.
    public var items: [QueueItem] { rows.compactMap(\.item) }
    /// True when at least one row can play. ADR 0037 §The pages item 2.
    public var canPlay: Bool { rows.contains { $0.item != nil } }

    /// Makes rows from feed and track answers without a read.
    public init(kind: Kind, feed: FeedResponse, tracks: [String: TrackResponse]) {
        self.kind = kind
        fundingLinks = feed.fundingLinks
        subtitle = PageHeader.subtitle(kind: kind == .album ? .release : .publicPlaylist, feed: feed)
        imageURL = feed.imageURL.flatMap(URL.init(string:))
        releaseKind = feed.releaseKind
        trackCount = feed.tracks?.count
        release = kind == .album ? Release(feed: feed) : nil
        let entries: [(feedGuid: String?, trackGuid: String?, title: String?, duration: Int?)]
        switch kind {
        case .album:
            entries = (feed.tracks ?? []).map {
                (feed.feedGuid, $0.trackGuid, $0.title, $0.durationSecs)
            }
        case .playlist:
            entries = (feed.remoteItems ?? []).map {
                ($0.remoteFeedGuid, $0.remoteTrackGuid, $0.title, nil)
            }
        }

        var queueItems: [QueueItem] = []
        rows = entries.enumerated().map { index, entry in
            let track = entry.feedGuid.flatMap { feedGuid in
                entry.trackGuid.flatMap { trackGuid in tracks[Self.key(feedGuid: feedGuid, trackGuid: trackGuid)] }
            }
            let item = track.flatMap(Self.queueItem)
            let contextIndex = item.map { _ in queueItems.count }
            if let item { queueItems.append(item) }
            return Row(
                id: index,
                title: track?.title ?? entry.title ?? "",
                artist: track?.releaseArtist,
                durationSeconds: track?.durationSecs.map(Double.init) ?? entry.duration.map(Double.init),
                imageURL: (track?.trackImageURL ?? track?.imageURL ?? track?.feedImageURL).flatMap(URL.init(string:)),
                item: item,
                contextIndex: contextIndex
            )
        }
    }

    /// Reads the feed, then reads each resolvable track in sequence.
    public static func load(
        kind: Kind, feedGuid: String, client: MusicIndexClient, now: Double
    ) async throws -> BrowserContext {
        let feed: FeedResponse = try await client.object(.feed(guid: feedGuid), now: now)
        let references: [(String, String)]
        switch kind {
        case .album:
            references = (feed.tracks ?? []).map { (feed.feedGuid, $0.trackGuid) }
        case .playlist:
            references = (feed.remoteItems ?? []).compactMap { entry in
                guard let feedGuid = entry.remoteFeedGuid, let trackGuid = entry.remoteTrackGuid else { return nil }
                return (feedGuid, trackGuid)
            }
        }

        var tracks: [String: TrackResponse] = [:]
        for (trackFeedGuid, trackGuid) in references {
            do {
                let track: TrackResponse = try await client.object(
                    .track(feedGuid: trackFeedGuid, trackGuid: trackGuid), now: now
                )
                tracks[key(feedGuid: trackFeedGuid, trackGuid: trackGuid)] = track
            } catch {
                // ADR 0037 §The sources of a context item 3: an unresolved track cannot play.
                continue
            }
        }
        return BrowserContext(kind: kind, feed: feed, tracks: tracks)
    }

    private static func queueItem(_ track: TrackResponse) -> QueueItem? {
        guard let enclosure = track.enclosureURL,
              let audioURL = URL(string: enclosure),
              let scheme = audioURL.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            return nil
        }
        let imageString = track.trackImageURL ?? track.imageURL ?? track.feedImageURL
        let image = imageString.flatMap(URL.init(string:))
        return QueueItem(
            feedGuid: track.feedGuid,
            trackGuid: track.trackGuid,
            title: track.title,
            artist: track.releaseArtist,
            imageURL: image,
            audioURL: audioURL,
            durationSeconds: track.durationSecs.map(Double.init)
        )
    }

    private static func key(feedGuid: String, trackGuid: String) -> String {
        "\(feedGuid)/\(trackGuid)"
    }
}
