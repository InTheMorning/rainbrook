import Foundation
import MusicIndexFFI
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// ADR 0037 §The data source item 4: HTTP calls also give the `Retry-After` header.
public protocol MusicIndexHTTP: Sendable {
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data)
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data)
}

/// Makes a JSON request for the browser. The relay uses its own request function.
public func musicIndexPOSTRequest(_ url: URL, json: String) -> URLRequest {
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = Data(json.utf8)
    return request
}

public struct MusicIndexObject<Value: Decodable & Sendable>: Decodable, Sendable {
    public let data: Value
}

public struct FeedTrackRow: Decodable, Sendable {
    public let trackGuid: String
    public let title: String
    public let pubDate: Int?
    public let durationSecs: Int?
    public let imageURL: String?
    public let trackImageURL: String?
    public let feedImageURL: String?
    enum CodingKeys: String, CodingKey {
        case trackGuid = "track_guid", title, pubDate = "pub_date", durationSecs = "duration_secs"
        case imageURL = "image_url", trackImageURL = "track_image_url", feedImageURL = "feed_image_url"
    }
}

public struct FeedResponse: Decodable, Sendable {
    public let feedGuid: String
    public let feedURL: String?
    public let title: String
    public let rawMedium: String?
    public let releaseArtist: String?
    public let releaseArtistSource: String?
    public let releaseDate: Int?
    public let lastBuildDate: Int?
    public let releaseKind: String?
    public let description: String?
    public let imageURL: String?
    public let publisherText: String?
    public let publisherFeedTitle: String?
    public let publisherFeedGuid: String?
    public let language: String?
    public let explicit: Bool?
    public let copyCount: Int?
    public let createdAt: Int?
    public let updatedAt: Int?
    public let tracks: [FeedTrackRow]?
    public let remoteItems: [RemoteItemRow]?
    public let publisher: [PublisherRow]?
    public let sourceLinks: [SourceLinkRow]?
    public let sourceIDs: [SourceIDRow]?
    enum CodingKeys: String, CodingKey {
        case feedGuid = "feed_guid", feedURL = "feed_url", title, rawMedium = "raw_medium"
        case releaseArtist = "release_artist", releaseArtistSource = "release_artist_source"
        case releaseDate = "release_date", lastBuildDate = "last_build_date", releaseKind = "release_kind"
        case description, imageURL = "image_url", publisherText = "publisher_text"
        case publisherFeedTitle = "publisher_feed_title", publisherFeedGuid = "publisher_feed_guid"
        case language, explicit, copyCount = "copy_count", createdAt = "created_at", updatedAt = "updated_at"
        case tracks, remoteItems = "remote_items", publisher
        case sourceLinks = "source_links", sourceIDs = "source_ids"
    }
}

public struct SourceLinkRow: Decodable, Sendable {
    public let position: Int
    public let linkType: String
    public let url: String?
    public let label: String?

    enum CodingKeys: String, CodingKey {
        case position, linkType = "link_type", url, label
    }
}

public struct SourceIDRow: Decodable, Sendable {
    public let position: Int
    public let scheme: String
    public let value: String
}

extension FeedResponse {
    /// ADR 0048 item 36: at most three funding links, in position sequence.
    /// The crate musicindex-relay-client checks each link (`relaySupportLink(url:label:)`). An invalid link is
    /// skipped, and the next valid link takes its place.
    public var fundingLinks: [RelaySupportLink] {
        let rows = (sourceLinks ?? []).sorted { $0.position < $1.position }.filter { $0.linkType == "funding" }
        let links = rows.lazy.compactMap { row in row.url.flatMap { relaySupportLink(url: $0, label: row.label) } }
        return Array(links.prefix(3))
    }

    public var websiteURL: URL? {
        (sourceLinks ?? []).sorted { $0.position < $1.position }
            .first { $0.linkType == "website" }?.url.flatMap(URL.init(string:))
    }

    public var npub: String? {
        (sourceIDs ?? []).sorted { $0.position < $1.position }
            .first { $0.scheme == "nostr_npub" }?.value
    }
}

public struct RemoteItemRow: Decodable, Sendable {
    public let remoteFeedGuid: String?
    public let remoteTrackGuid: String?
    public let title: String?
    enum CodingKeys: String, CodingKey { case remoteFeedGuid = "remote_feed_guid", remoteTrackGuid = "remote_track_guid", title }
}

public struct PublisherRow: Codable, Hashable, Sendable {
    public let publisherFeedGuid: String?
    public let remoteFeedTitle: String?
    public let direction: String?
    public let musicFeedGuid: String?
    public var remoteReleaseArtist: String? = nil
    public var remoteReleaseArtistSource: String? = nil
    public var twoWayValidated: Bool? = nil
    public var roleAgreement: String? = nil
    public var publisherRel: String? = nil
    public var musicRel: String? = nil
    enum CodingKeys: String, CodingKey {
        case publisherFeedGuid = "publisher_feed_guid", remoteFeedTitle = "remote_feed_title"
        case direction, musicFeedGuid = "music_feed_guid"
        case remoteReleaseArtist = "remote_release_artist", remoteReleaseArtistSource = "remote_release_artist_source"
        case twoWayValidated = "two_way_validated", roleAgreement = "role_agreement"
        case publisherRel = "publisher_rel", musicRel = "music_rel"
    }
}

public enum MusicIndexError: Error, Equatable, Sendable {
    case stopped(untilSeconds: Double)
    case status(Int)
    case decode
    case privateItem
}

/// ADR 0037 §The data source items 4 and 5.
public actor MusicIndexClient {
    public static let defaultBase = URL(string: "https://api.musicindex.org")!

    /// The launch argument that sets the base address for a test run, for example
    /// `-rainbrook.musicIndexAPIBase http://192.168.1.20:8008`. Operator choice, 2026-12-09, in
    /// `docs/tasks/test-tools-task-001-api-base-argument.md`.
    public static let baseArgumentKey = "rainbrook.musicIndexAPIBase"

    /// The base address that the app uses, and the argument value that it did not accept.
    public struct BaseChoice: Equatable, Sendable {
        public let base: URL
        public let rejected: String?
    }

    /// Gives the base address from the launch argument. Only a debug build reads the argument. A release build
    /// always gets `defaultBase`. A value that is not an absolute `http` or `https` address with a host gives
    /// `defaultBase` and the rejected value.
    public static func base(argument: String?, debugBuild: Bool) -> BaseChoice {
        guard debugBuild, let argument else { return BaseChoice(base: defaultBase, rejected: nil) }
        guard let url = URL(string: argument), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", let host = url.host, !host.isEmpty
        else { return BaseChoice(base: defaultBase, rejected: argument) }
        return BaseChoice(base: url, rejected: nil)
    }
    public nonisolated let http: any MusicIndexHTTP
    public nonisolated let base: URL
    private var stoppedUntil: Double?
    /// The options of the last answer with status 200. Null before that answer.
    private(set) var cachedNodeOptions: NodeOptions?
    private var nodeOptionsTask: Task<NodeOptions, Never>?
    /// True while a read of the options is open. The tests wait for its end.
    var isReadingNodeOptions: Bool { nodeOptionsTask != nil }
    private let savedFilter: SavedCatalogFilter?

    public init(http: any MusicIndexHTTP, base: URL = defaultBase, savedFilter: SavedCatalogFilter? = nil) {
        self.http = http
        self.base = base
        self.savedFilter = savedFilter
    }

    private func filterSource() async -> SavedCatalogFilter {
        if let savedFilter { return savedFilter }
        return await SavedCatalogFilter.shared
    }

    /// ADR 0047 §The value of an on-demand item: reads the value recipients of one track through the shared HTTP
    /// pause. The lib makes the URL and decodes the answer. The lib gives no URL for a local key (ADR 0045 item 7),
    /// so a local key does not reach HTTP. A failed read gives nil. `group` is the medium group of the queue item or
    /// the record: a podcast item reads its value in the group podcast (musicindex ADR 0149 R-PODSEARCH-5).
    public func trackValue(feedGuid: String, trackGuid: String, group: MediumGroup, playID: String,
                           now: Double) async -> BoostTrackValue? {
        guard let address = boostTrackValueUrl(base: base.absoluteString, feedGuid: feedGuid, trackGuid: trackGuid,
                                               group: group),
              let url = URL(string: address),
              let answer = try? await response(url: url, now: now), answer.status == 200 else { return nil }
        return boostReadTrackValue(bytes: answer.body, playId: playID)
    }

    /// Reads the feed of a play for its value, in the medium group of the queue item or the record (musicindex ADR
    /// 0149 R-PODSEARCH-5 item 4). The crate reads the body. Nil when the status is not 200 or the body has no data
    /// object. Then the play gives no value payload (musicindex ADR 0117 R-CORE-1).
    public func trackValueFeed(guid: String, group: MediumGroup, now: Double) async -> BoostTrackValueFeed? {
        guard let body = try? await feedBody(guid: guid, group: group, now: now) else { return nil }
        return boostReadTrackValueFeed(bytes: body)
    }

    /// Reads the feed of the track information screen, in the medium group of the queue item or the live item. The
    /// screen also shows the website, the npub and the RSS URL, which the value read of the crate does not give.
    public func feed(guid: String, group: MediumGroup, now: Double) async throws -> FeedResponse {
        let body = try await feedBody(guid: guid, group: group, now: now)
        do { return try JSONDecoder().decode(MusicIndexObject<FeedResponse>.self, from: body).data }
        catch { throw MusicIndexError.decode }
    }

    /// The body of a feed read with status 200. The crate makes the URL. It gives no URL for a local key (ADR 0045
    /// item 7), so a local key does not reach HTTP.
    private func feedBody(guid: String, group: MediumGroup, now: Double) async throws -> Data {
        guard let address = boostTrackValueFeedUrl(base: base.absoluteString, feedGuid: guid, group: group),
              let url = URL(string: address) else { throw MusicIndexError.privateItem }
        let answer = try await response(url: url, now: now)
        guard answer.status == 200 else { throw MusicIndexError.status(answer.status) }
        return answer.body
    }

    /// Reads the node options one time through the shared HTTP pause. After a failed read, the next call reads again.
    public func readNodeOptions(now: Double) async -> NodeOptions {
        if let cachedNodeOptions { return cachedNodeOptions }
        return await refreshNodeOptions(now: now)
    }

    /// Reads the node options again, because the node can change while the app runs. A failed read keeps the known
    /// options.
    public func refreshNodeOptions(now: Double) async -> NodeOptions {
        if let nodeOptionsTask { return await nodeOptionsTask.value }
        let task = Task { await self.fetchNodeOptions(now: now) }
        nodeOptionsTask = task
        return await task.value
    }

    private func fetchNodeOptions(now: Double) async -> NodeOptions {
        let options: NodeOptions
        var successful = false
        do {
            let url = URL(string: nodeOptionsUrl(baseUrl: base.absoluteString))!
            let answer = try await response(url: url, now: now)
            options = nodeOptions(status: UInt16(clamping: answer.status), body: answer.body)
            // The crate gives the default options for a body that it cannot read, so the app examines the body.
            successful = answer.status == 200 && (try? JSONSerialization.jsonObject(with: answer.body)) is [String: Any]
        } catch {
            options = nodeOptions(status: 0, body: Data())
        }
        if !successful, let cachedNodeOptions {
            nodeOptionsTask = nil
            return cachedNodeOptions
        }
        let source = await filterSource()
        await source.setFields(options.filterFields)
        if successful { cachedNodeOptions = options }
        nodeOptionsTask = nil
        return options
    }

    private func response(url: URL, now: Double) async throws -> (status: Int, retryAfter: String?, body: Data) {
        if let stoppedUntil, now < stoppedUntil { throw MusicIndexError.stopped(untilSeconds: stoppedUntil) }
        let answer = try await http.get(url)
        if answer.status == 429 {
            let until = now + RetryAfter.seconds(header: answer.retryAfter)
            stoppedUntil = until
            throw MusicIndexError.stopped(untilSeconds: until)
        }
        return answer
    }
}

/// ADR 0037 §The data source item 4: integer seconds, with 30 s for an invalid header.
/// Inference: the HTTP date form is not necessary, because stophammer sends no header on 2026-12-02.
public enum RetryAfter {
    public static func seconds(header: String?) -> Double {
        let trimmed = header?.trimmingCharacters(in: .whitespaces)
        let seconds = trimmed.flatMap { Int($0) }.map { max(0, $0) } ?? 30
        return Double(seconds)
    }
}

extension BoostTrackValueFeed {
    /// The value payload of an on-demand play. The play gives it only when the feed read gave a result: status 200
    /// and a data object (musicindex ADR 0117 R-CORE-1).
    public static func playPayload(feed: BoostTrackValueFeed?, value: BoostTrackValue?) -> RelayValuePayload? {
        feed == nil ? nil : value?.payload
    }
}
