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

/// ADR 0037 §The data source: the routes of the browser.
public enum MusicIndexRoute: Equatable, Sendable {
    case feed(guid: String)
    case feedsByName(artistKey: String)
    case playlistPublishers
    case artistFacts
    case track(feedGuid: String, trackGuid: String)
    case trackValue(feedGuid: String, trackGuid: String)

    /// ADR 0045 item 7 and musicindex ADR 0124 R-PRIVATE-3 item 4: true when a feed key, a track key or an artist
    /// key of the route is a local key. A search text is not a key, so this value does not examine it.
    public var holdsPrivateKey: Bool {
        let keys: [String?]
        switch self {
        case .feed(let guid): keys = [guid]
        case .feedsByName(let artistKey): keys = [artistKey]
        case .track(let feedGuid, let trackGuid), .trackValue(let feedGuid, let trackGuid): keys = [feedGuid, trackGuid]
        case .playlistPublishers, .artistFacts: keys = []
        }
        return keys.contains { $0?.hasPrefix("private:") == true }
    }

    public var catalogRoute: ListRoute? {
        switch self {
        case .feedsByName: .feedsByName
        case .playlistPublishers: .playlistPublishers
        default: nil
        }
    }

    public func filterParams(_ filter: ListFilter?) -> ListFilterParams {
        guard let filter, let route = catalogRoute else { return ListFilterParams(state: .off, params: []) }
        return listFilterParams(filter: filter, route: route, medium: nil)
    }

    public func url(base: URL, cursor: String?, filter: ListFilter? = nil) -> URL {
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        var path: String
        var items: [URLQueryItem] = []
        switch self {
        case .feed(let guid):
            path = "/v1/feeds/\(Self.pathComponent(guid))"
            items.append(URLQueryItem(name: "include", value: "tracks,remote_items,publisher,source_links,source_ids"))
        case .feedsByName(let artistKey):
            path = "/v1/feeds/by-name"
            items.append(URLQueryItem(name: "artist_key", value: artistKey))
        case .artistFacts:
            path = "/v1/feeds/recent"
            items = [URLQueryItem(name: "medium", value: "publisher"),
                     URLQueryItem(name: "include", value: "link_facts"),
                     URLQueryItem(name: "limit", value: "200")]
        case .playlistPublishers:
            path = "/v1/feeds/playlist-publishers"
            items.append(URLQueryItem(name: "limit", value: "200"))
        case .trackValue(let feedGuid, let trackGuid):
            path = "/v1/feeds/\(Self.pathComponent(feedGuid))/tracks/\(Self.pathComponent(trackGuid))"
            items.append(URLQueryItem(name: "include", value: "payment_routes"))
        case .track(let feedGuid, let trackGuid):
            path = "/v1/feeds/\(Self.pathComponent(feedGuid))/tracks/\(Self.pathComponent(trackGuid))"
        }
        items += filterParams(filter).params.map { URLQueryItem(name: $0.name, value: $0.value) }
        if let cursor { items.append(URLQueryItem(name: "cursor", value: cursor)) }
        components.percentEncodedPath = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        components.queryItems = items
        return components.url!
    }

    private static func pathComponent(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-._~"))) ?? value
    }
}

public struct MusicIndexPagination: Decodable, Equatable, Sendable {
    public let cursor: String?
    public let hasMore: Bool
    enum CodingKeys: String, CodingKey { case cursor, hasMore = "has_more" }
}

public struct MusicIndexPage<Row: Decodable & Sendable>: Decodable, Sendable {
    public let rows: [Row]
    public let pagination: MusicIndexPagination
    enum CodingKeys: String, CodingKey { case data, pagination }
    public init(rows: [Row], pagination: MusicIndexPagination) {
        self.rows = rows
        self.pagination = pagination
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        rows = try values.decode([Row].self, forKey: .data)
        pagination = try values.decode(MusicIndexPagination.self, forKey: .pagination)
    }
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

    public var releaseLink: ReleasePublisherLink? {
        guard direction == "music_to_publisher", let publisherFeedGuid else { return nil }
        return ReleasePublisherLink(
            feedGuid: publisherFeedGuid, remoteFeedTitle: remoteFeedTitle,
            remoteReleaseArtist: remoteReleaseArtist, remoteReleaseArtistSource: remoteReleaseArtistSource,
            twoWayValidated: twoWayValidated ?? false, roleAgreement: roleAgreement,
            publisherRel: publisherRel, musicRel: musicRel
        )
    }
}

public struct PublisherFactsRow: Decodable, Sendable {
    public let feedGuid: String
    public let title: String
    public let imageURL: String?
    public let releaseArtist: String?
    public let releaseArtistSource: String?
    public let twoWayLinkCount: Int64?
    public let twoWayPlaylistLinkCount: Int64?
    public let agreedRoles: [String]?
    public let confirmedReleaseArtists: [String]?
    public let firstNamedCount: Int64?

    enum CodingKeys: String, CodingKey {
        case feedGuid = "feed_guid", title, imageURL = "image_url", releaseArtist = "release_artist"
        case releaseArtistSource = "release_artist_source", twoWayLinkCount = "two_way_link_count"
        case twoWayPlaylistLinkCount = "two_way_playlist_link_count", agreedRoles = "agreed_roles"
        case confirmedReleaseArtists = "confirmed_release_artists", firstNamedCount = "first_named_count"
    }

    public var facts: PublisherFacts {
        PublisherFacts(title: title, releaseArtist: releaseArtist, releaseArtistSource: releaseArtistSource,
                       twoWayLinkCount: twoWayLinkCount, twoWayPlaylistLinkCount: twoWayPlaylistLinkCount,
                       agreedRoles: agreedRoles, confirmedReleaseArtists: confirmedReleaseArtists,
                       firstNamedCount: firstNamedCount)
    }
}

public struct FeedSummaryRow: Decodable, Sendable {
    public let feedGuid: String
    public let title: String
    public let releaseArtist: String?
    public let releaseDate: Int?
    public let imageURL: String?
    public let sortName: String?
    enum CodingKeys: String, CodingKey {
        case feedGuid = "feed_guid", title, releaseArtist = "release_artist", releaseDate = "release_date"
        case imageURL = "image_url", sortName = "sort_name"
    }
}

public struct PlaylistPublisherRow: Decodable, Sendable {
    public let feedGuid: String
    public let title: String
    public let imageURL: String?
    public let agreedRoles: [String]?
    public let twoWayPlaylistLinkCount: Int64?
    public let newestPlaylistAt: Int64?

    enum CodingKeys: String, CodingKey {
        case feedGuid = "feed_guid", title, imageURL = "image_url", agreedRoles = "agreed_roles"
        case twoWayPlaylistLinkCount = "two_way_playlist_link_count", newestPlaylistAt = "newest_playlist_at"
    }

    public var curatorItem: CuratorRouteItem {
        CuratorRouteItem(feedGuid: feedGuid, title: title, agreedRoles: agreedRoles,
                        twoWayPlaylistLinkCount: twoWayPlaylistLinkCount, newestPlaylistAt: newestPlaylistAt)
    }
}

public struct TrackResponse: Decodable, Sendable {
    public let trackGuid: String
    public let feedGuid: String
    public let title: String
    public let pubDate: Int?
    public let durationSecs: Int?
    public let imageURL: String?
    public let trackImageURL: String?
    public let feedImageURL: String?
    public let language: String?
    public let enclosureURL: String?
    public let enclosureType: String?
    public let enclosureBytes: Int?
    public let trackNumber: Int?
    public let explicit: Bool?
    public let description: String?
    public let feedTitle: String?
    public let releaseArtist: String?
    public let paymentRoutes: [PaymentRouteRow]?
    enum CodingKeys: String, CodingKey {
        case trackGuid = "track_guid", feedGuid = "feed_guid", title, pubDate = "pub_date"
        case durationSecs = "duration_secs", imageURL = "image_url", trackImageURL = "track_image_url"
        case feedImageURL = "feed_image_url", language, enclosureURL = "enclosure_url"
        case enclosureType = "enclosure_type", enclosureBytes = "enclosure_bytes", trackNumber = "track_number"
        case explicit, description, feedTitle = "feed_title", releaseArtist = "release_artist"
        case paymentRoutes = "payment_routes"
    }
}

extension TrackResponse {
    /// ADR 0047 §The value of an on-demand item: the play of this track for the crate. The crate keeps each
    /// payable route and makes the payload (musicindex-relay-client `on_demand_payload`).
    public func valuePlay(playID: UUID) -> RelayTrackPlay {
        RelayTrackPlay(
            title: title, feedGuid: feedGuid, itemGuid: trackGuid, feedTitle: feedTitle, playId: playID.uuidString,
            destinations: (paymentRoutes ?? []).compactMap { route in
                payableDestination(route: RelayRoute(
                    kind: route.routeType, address: route.address, name: route.recipientName,
                    split: route.split, fee: route.fee == true,
                    customKey: route.customKey, customValue: route.customValue
                ))
            }
        )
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

    /// Reads one page. `now` is seconds on a monotonic clock that the caller gives.
    public func page<Row: Decodable & Sendable>(
        _ route: MusicIndexRoute, cursor: String?, now: Double
    ) async throws -> MusicIndexPage<Row> {
        let filter = await currentFilter(route, now: now)
        return try await page(route, cursor: cursor, now: now, filter: filter)
    }

    private func page<Row: Decodable & Sendable>(
        _ route: MusicIndexRoute, cursor: String?, now: Double, filter: ListFilter?
    ) async throws -> MusicIndexPage<Row> {
        if route.filterParams(filter).state.blocksRequest {
            return MusicIndexPage(rows: [], pagination: MusicIndexPagination(cursor: nil, hasMore: false))
        }
        let data = try await response(route, cursor: cursor, now: now, filter: filter)
        do { return try JSONDecoder().decode(MusicIndexPage<Row>.self, from: data) }
        catch { throw MusicIndexError.decode }
    }

    /// Reads pages until `has_more` is false, a maximum of 10 pages. Gives all rows in order.
    public func all<Row: Decodable & Sendable>(_ route: MusicIndexRoute, now: Double) async throws -> [Row] {
        let filter = await currentFilter(route, now: now)
        return try await all(route, now: now, filter: filter)
    }

    public func all<Row: Decodable & Sendable>(
        _ route: MusicIndexRoute, now: Double, filter: ListFilter?
    ) async throws -> [Row] {
        var rows: [Row] = []
        var cursor: String?
        for index in 0..<10 {
            let current: MusicIndexPage<Row> = try await page(route, cursor: cursor, now: now, filter: filter)
            rows.append(contentsOf: current.rows)
            guard current.pagination.hasMore, index < 9, let next = current.pagination.cursor else { return rows }
            cursor = next
        }
        return rows
    }

    private func filterSource() async -> SavedCatalogFilter {
        if let savedFilter { return savedFilter }
        return await SavedCatalogFilter.shared
    }

    private func currentFilter(_ route: MusicIndexRoute, now: Double) async -> ListFilter? {
        guard route.catalogRoute != nil else { return nil }
        let source = await filterSource()
        if cachedNodeOptions == nil, await source.filter != nil { _ = await readNodeOptions(now: now) }
        return await source.filter
    }

    /// Reads one object, for example a feed or a track.
    public func object<Value: Decodable & Sendable>(_ route: MusicIndexRoute, now: Double) async throws -> Value {
        let data = try await response(route, cursor: nil, now: now)
        do { return try JSONDecoder().decode(MusicIndexObject<Value>.self, from: data).data }
        catch { throw MusicIndexError.decode }
    }

    /// Reads the node options one time through the shared HTTP pause. After a failed read, the next call reads again.
    public func readNodeOptions(now: Double) async -> NodeOptions {
        if let cachedNodeOptions { return cachedNodeOptions }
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
            successful = answer.status == 200
        } catch {
            options = nodeOptions(status: 0, body: Data())
        }
        let source = await filterSource()
        await source.setFields(options.filterFields)
        if successful { cachedNodeOptions = options }
        nodeOptionsTask = nil
        return options
    }

    private func response(_ route: MusicIndexRoute, cursor: String?, now: Double, filter: ListFilter? = nil) async throws -> Data {
        guard !route.holdsPrivateKey else { throw MusicIndexError.privateItem }
        let url = route.url(base: base, cursor: cursor, filter: filter)
        let answer = try await response(url: url, now: now)
        guard answer.status == 200 else { throw MusicIndexError.status(answer.status) }
        return answer.body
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

/// Stophammer docs/API.md at e829451, lines 2423 to 2430.
public struct PaymentRouteRow: Decodable, Equatable, Sendable {
    public let recipientName: String?
    public let routeType: String
    public let address: String
    public let customKey: String?
    public let customValue: String?
    public let split: Double?
    public let fee: Bool?

    enum CodingKeys: String, CodingKey {
        case recipientName = "recipient_name", routeType = "route_type", address
        case customKey = "custom_key", customValue = "custom_value", split, fee
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        recipientName = try values.decodeIfPresent(String.self, forKey: .recipientName)
        routeType = try values.decode(String.self, forKey: .routeType)
        address = try values.decode(String.self, forKey: .address)
        customKey = try values.decodeIfPresent(String.self, forKey: .customKey)
        customValue = try values.decodeIfPresent(String.self, forKey: .customValue)
        split = try? values.decode(Double.self, forKey: .split)
        fee = try values.decodeIfPresent(Bool.self, forKey: .fee)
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
