import Foundation
import MusicIndexFFI

/// ADR 0037 §The data source item 4: one GET that also gives the `Retry-After` header.
public protocol MusicIndexHTTP: Sendable {
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data)
}

public enum LiveItemsView: Equatable, Sendable {
    case now
    case upcoming
    case allEnded
}

/// ADR 0037 §The data source: the routes of the browser.
public enum MusicIndexRoute: Equatable, Sendable {
    case liveItems(view: LiveItemsView)
    case search(entity: SearchEntity, request: SearchRequest)
    case nodeCapabilities
    case artistNames(from: String)
    case feed(guid: String)
    case feedsByName(artistKey: String)
    case recentFeeds(artistKey: String?, medium: String? = nil, limit: Int? = nil)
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
        case .recentFeeds(let artistKey, _, _): keys = [artistKey]
        case .track(let feedGuid, let trackGuid), .trackValue(let feedGuid, let trackGuid): keys = [feedGuid, trackGuid]
        case .liveItems, .search, .nodeCapabilities, .artistNames, .playlistPublishers, .artistFacts: keys = []
        }
        return keys.contains { $0?.hasPrefix("private:") == true }
    }

    public func url(base: URL, cursor: String?) -> URL {
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)!
        var path: String
        var items: [URLQueryItem] = []
        switch self {
        case .liveItems(let view):
            path = "/v1/live-items"
            switch view {
            case .now: items.append(URLQueryItem(name: "view", value: "now"))
            case .upcoming: items.append(URLQueryItem(name: "view", value: "upcoming"))
            case .allEnded:
                items.append(URLQueryItem(name: "view", value: "all"))
                items.append(URLQueryItem(name: "status", value: "ended"))
            }
        case .search(let entity, let request):
            path = "/v1/search"
            let type: String
            switch entity {
            case .feed: type = "feed"
            case .track: type = "track"
            case .publisher: type = "publisher"
            }
            items.append(URLQueryItem(name: "type", value: type))
            if let q = request.q { items.append(URLQueryItem(name: "q", value: q)) }
            items += request.params.map { URLQueryItem(name: $0.name, value: $0.value) }
            // musicindex ADR 0122 R-CLIENT-4 item 3: the type word of a publisher row needs its link facts
            // (Stophammer ADR 0076 §3).
            if entity == .publisher { items.append(URLQueryItem(name: "include", value: "link_facts")) }
        case .nodeCapabilities:
            path = "/v1/node/capabilities"
        case .artistNames(let from):
            path = "/v1/artist-names"
            items.append(URLQueryItem(name: "from", value: from))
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
        case .recentFeeds(let artistKey, let medium, let limit):
            path = "/v1/feeds/recent"
            if let artistKey { items.append(URLQueryItem(name: "artist_key", value: artistKey)) }
            if let medium { items.append(URLQueryItem(name: "medium", value: medium)) }
            if let limit { items.append(URLQueryItem(name: "limit", value: String(limit))) }
        case .trackValue(let feedGuid, let trackGuid):
            path = "/v1/feeds/\(Self.pathComponent(feedGuid))/tracks/\(Self.pathComponent(trackGuid))"
            items.append(URLQueryItem(name: "include", value: "payment_routes"))
        case .track(let feedGuid, let trackGuid):
            path = "/v1/feeds/\(Self.pathComponent(feedGuid))/tracks/\(Self.pathComponent(trackGuid))"
        }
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
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        rows = try values.decode([Row].self, forKey: .data)
        pagination = try values.decode(MusicIndexPagination.self, forKey: .pagination)
    }
}

public struct MusicIndexObject<Value: Decodable & Sendable>: Decodable, Sendable {
    public let data: Value
}

public struct LiveItemRow: Decodable, Sendable {
    public let feedGuid: String
    public let feedTitle: String?
    public let feedImageURL: String?
    public let liveItemGuid: String
    public let title: String
    public let status: String
    public let contentLink: String?
    public let scheduledStart: Int?
    public let scheduledEnd: Int?
    /// stophammer ADR 0125: each `podcast:liveValue` of the live item, in the sequence of the feed.
    public let liveValues: [LiveValueEntry]?
    /// The first live value. A node before stophammer ADR 0125 gives only this value.
    public let liveValueURI: String?
    public let liveValueProtocol: String?
    public let confirmingRelay: Bool?
    public let inNowView: Bool?
    public let inUpcomingView: Bool?
    public let link: String?
    public let linkSchemeAdded: Bool?
    public let enclosureURL: String?
    public let enclosureType: String?
    public let alternateEnclosures: [AlternateEnclosure]?
    enum CodingKeys: String, CodingKey {
        case feedGuid = "feed_guid", feedTitle = "feed_title", feedImageURL = "feed_image_url"
        case liveItemGuid = "live_item_guid", title, status, contentLink = "content_link"
        case scheduledStart = "scheduled_start", scheduledEnd = "scheduled_end"
        case liveValues = "live_values"
        case liveValueURI = "live_value_uri", liveValueProtocol = "live_value_protocol"
        case confirmingRelay = "confirming_relay", inNowView = "in_now_view", inUpcomingView = "in_upcoming_view"
        case link, linkSchemeAdded = "link_scheme_added", enclosureURL = "enclosure_url"
        case enclosureType = "enclosure_type", alternateEnclosures = "alternate_enclosures"
    }
}

extension LiveItemRow {
    /// The live values for `selectLiveValue`. A null protocol gives an empty text, so the value is not selected.
    public var liveValueTags: [LiveValueTag] {
        if let liveValues {
            return liveValues.map { LiveValueTag(uri: $0.uri, protocol: $0.protocol ?? "") }
        }
        guard let liveValueURI else { return [] }
        return [LiveValueTag(uri: liveValueURI, protocol: liveValueProtocol ?? "")]
    }
}

/// One live value of a live item (stophammer ADR 0125).
public struct LiveValueEntry: Decodable, Sendable {
    public let uri: String
    public let `protocol`: String?
}

public struct AlternateEnclosure: Decodable, Sendable {
    public let url: String?
    public let type: String?
    public let length: Int?
}

public struct SearchRow: Decodable, Sendable {
    public let releaseKind: String?
    public let medium: String?
    public let agreedRoles: [String]?
    public let entityType: String
    public let entityID: String
    public let feedGuid: String?
    public let href: String?
    public let title: String?
    public let feedTitle: String?
    public let feedImageURL: String?
    public let trackImageURL: String?
    public let releaseArtist: String?
    public let episodeCount: Int?
    public let pubDate: Int?
    public let trackArtist: String?
    public let durationSecs: Int?
    public let rawMedium: String?
    public let releaseArtistSource: String?
    /// The link facts of a `publisher` row with `include=link_facts` (Stophammer ADR 0076 §3).
    public let twoWayLinkCount: Int64?
    public let twoWayPlaylistLinkCount: Int64?
    public let confirmedReleaseArtists: [String]?
    public let firstNamedCount: Int64?
    enum CodingKeys: String, CodingKey {
        case agreedRoles = "agreed_roles"
        case releaseKind = "release_kind", medium, rawMedium = "raw_medium"
        case entityType = "entity_type", entityID = "entity_id", feedGuid = "feed_guid", href, title
        case feedTitle = "feed_title", feedImageURL = "feed_image_url", trackImageURL = "track_image_url"
        case releaseArtist = "release_artist", releaseArtistSource = "release_artist_source"
        case episodeCount = "episode_count", pubDate = "pub_date"
        case trackArtist = "track_artist", durationSecs = "duration_secs"
        case twoWayLinkCount = "two_way_link_count", twoWayPlaylistLinkCount = "two_way_playlist_link_count"
        case confirmedReleaseArtists = "confirmed_release_artists", firstNamedCount = "first_named_count"
    }

    /// The facts of `searchRowTypeWord` (musicindex ADR 0122 R-CLIENT-4).
    public func typeWordFacts(entity: SearchRowEntity) -> SearchRowFacts {
        SearchRowFacts(
            entity: entity, medium: medium ?? rawMedium, releaseKind: releaseKind,
            episodeCount: episodeCount.map(Int64.init),
            publisher: PublisherFacts(
                title: title ?? "", releaseArtist: releaseArtist, releaseArtistSource: releaseArtistSource,
                twoWayLinkCount: twoWayLinkCount, twoWayPlaylistLinkCount: twoWayPlaylistLinkCount,
                agreedRoles: agreedRoles, confirmedReleaseArtists: confirmedReleaseArtists,
                firstNamedCount: firstNamedCount
            )
        )
    }
}

public struct ArtistNameRow: Decodable, Sendable {
    public let kind: String
    public let name: String
    public let sortName: String
    public let key: String
    public let feedGuid: String?
    public let imageURL: String?
    public let releaseCount: Int?
    public let newestReleaseAt: Int?
    enum CodingKeys: String, CodingKey {
        case kind, name, sortName = "sort_name", key, feedGuid = "feed_guid", imageURL = "image_url"
        case releaseCount = "release_count", newestReleaseAt = "newest_release_at"
    }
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
    /// ADR 0040 item 36: at most three funding links, in position sequence.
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
    public var confirmedPublisher: PlaylistPublisherLink? = nil
    public var unconfirmedPublisher: PlaylistPublisherLink? = nil
    enum CodingKeys: String, CodingKey {
        case feedGuid = "feed_guid", title, releaseArtist = "release_artist", releaseDate = "release_date"
        case imageURL = "image_url", sortName = "sort_name"
        case confirmedPublisher = "confirmed_publisher", unconfirmedPublisher = "unconfirmed_publisher"
    }
}

public struct PlaylistPublisherLink: Decodable, Sendable {
    public let feedGuid: String
    public let title: String?
    public let role: String?
    public let roleAgreement: String?

    enum CodingKeys: String, CodingKey {
        case feedGuid = "feed_guid", title, role, roleAgreement = "role_agreement"
    }

    public var curatorLink: CuratorPlaylistLink {
        CuratorPlaylistLink(feedGuid: feedGuid, role: role, roleAgreement: roleAgreement)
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
    /// ADR 0036 §The value of an on-demand item: the play of this track for the crate. The crate keeps each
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
    private let http: any MusicIndexHTTP
    private let base: URL
    private var stoppedUntil: Double?

    public init(http: any MusicIndexHTTP, base: URL = defaultBase) {
        self.http = http
        self.base = base
    }

    /// Reads one page. `now` is seconds on a monotonic clock that the caller gives.
    public func page<Row: Decodable & Sendable>(
        _ route: MusicIndexRoute, cursor: String?, now: Double
    ) async throws -> MusicIndexPage<Row> {
        let data = try await response(route, cursor: cursor, now: now)
        do { return try JSONDecoder().decode(MusicIndexPage<Row>.self, from: data) }
        catch { throw MusicIndexError.decode }
    }

    /// Reads pages until `has_more` is false, a maximum of 10 pages. Gives all rows in order.
    public func all<Row: Decodable & Sendable>(_ route: MusicIndexRoute, now: Double) async throws -> [Row] {
        var rows: [Row] = []
        var cursor: String?
        for index in 0..<10 {
            let current: MusicIndexPage<Row> = try await page(route, cursor: cursor, now: now)
            rows.append(contentsOf: current.rows)
            guard current.pagination.hasMore, index < 9, let next = current.pagination.cursor else { return rows }
            cursor = next
        }
        return rows
    }

    /// Reads one object, for example a feed or a track.
    public func object<Value: Decodable & Sendable>(_ route: MusicIndexRoute, now: Double) async throws -> Value {
        let data = try await response(route, cursor: nil, now: now)
        do { return try JSONDecoder().decode(MusicIndexObject<Value>.self, from: data).data }
        catch { throw MusicIndexError.decode }
    }

    public func document<Value: Decodable & Sendable>(_ route: MusicIndexRoute, now: Double) async throws -> Value {
        let data = try await response(route, cursor: nil, now: now)
        do { return try JSONDecoder().decode(Value.self, from: data) }
        catch { throw MusicIndexError.decode }
    }

    private func response(_ route: MusicIndexRoute, cursor: String?, now: Double) async throws -> Data {
        guard !route.holdsPrivateKey else { throw MusicIndexError.privateItem }
        let url = route.url(base: base, cursor: cursor)
        if let stoppedUntil, now < stoppedUntil { throw MusicIndexError.stopped(untilSeconds: stoppedUntil) }
        let answer = try await http.get(url)
        if answer.status == 429 {
            let until = now + RetryAfter.seconds(header: answer.retryAfter)
            stoppedUntil = until
            throw MusicIndexError.stopped(untilSeconds: until)
        }
        guard answer.status == 200 else { throw MusicIndexError.status(answer.status) }
        return answer.body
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
