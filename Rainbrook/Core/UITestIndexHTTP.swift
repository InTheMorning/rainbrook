import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The fixed index answers of the UI tests (musicindex ADR 0149, Search finds podcasts). A debug build uses it with
/// the test data of `UITestLaunchData`. It answers only the search requests, the newest shows and the pages of one show
/// and one episode on `UITestLaunchData.indexBase`. Each other request fails as a read of the `.invalid` host fails, so
/// the other screens stay as the audit baseline gives them.
///
/// With `noPodcasts`, it is a node with no group `podcast`: each `/podcast/v1/` path gives 404 (R-PODSEARCH-2 and
/// R-PODSEARCH-4, ADR 0140 R-LIVETAB-1 item 4). The music live items then come after `liveDelay`, so a UI test sees
/// the first view of the Live tab before an answer.
public struct UITestIndexHTTP: MusicIndexHTTP {
    /// The text that finds the test show and its episode.
    public static let podcastQuery = "homegrown"
    /// The text for which the podcast path gives 404, as a node with no group `podcast` gives (R-PODSEARCH-2).
    public static let noPodcastQuery = "nopodcast"
    public static let showGuid = "a1a1a1a1-0000-4000-8000-000000000201"
    public static let episodeGuid = "a1a1a1a1-0000-4000-8000-000000000202"
    public static let showTitle = "Homegrown Test Show"
    public static let episodeTitle = "Homegrown Test Episode"
    /// A second newest show with a short title. Its tile has one title line, and the tile of `showTitle` has two lines
    /// in the same row. Thus the UI test can examine the top position of the tiles of a row.
    public static let shortShowGuid = "a1a1a1a1-0000-4000-8000-000000000203"
    public static let shortShowTitle = "Short Show"
    public static let liveDelay: Duration = .seconds(4)

    public let noPodcasts: Bool

    public init(noPodcasts: Bool = false) {
        self.noPodcasts = noPodcasts
    }

    public func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        if noPodcasts, url.path == "/v1/live-items" { try await Task.sleep(for: Self.liveDelay) }
        guard let answer = Self.answer(url, noPodcasts: noPodcasts) else { throw URLError(.cannotFindHost) }
        return (answer.status, nil, Data(answer.body.utf8))
    }

    public func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.cannotFindHost)
    }

    /// The status and the body for `url`, or nil for a request that fails.
    static func answer(_ url: URL, noPodcasts: Bool = false) -> (status: Int, body: String)? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              "\(components.scheme ?? "")://\(components.host ?? "")" == UITestLaunchData.indexBase else { return nil }
        let query = components.queryItems?.first { $0.name == "q" }?.value
        if noPodcasts {
            if components.path.hasPrefix("/podcast/v1/") { return (404, "") }
            if components.path == "/v1/live-items" { return (200, list("[]")) }
        }
        switch components.path {
        case "/v1/search":
            return (200, list("[]"))
        case "/podcast/v1/search":
            if query == noPodcastQuery { return (404, "") }
            return (200, list(query == podcastQuery ? "[\(showRow),\(episodeRow)]" : "[]"))
        case "/podcast/v1/feeds/recent":
            return (200, list("[\(recentShow),\(shortRecentShow)]"))
        case "/podcast/v1/feeds/\(showGuid)":
            return (200, object(show))
        case "/podcast/v1/feeds/\(showGuid)/tracks/\(episodeGuid)":
            return (200, object(episode))
        default:
            return nil
        }
    }

    private static let meta = #""meta":{"api_version":"1","node_pubkey":"ui-test"}"#
    private static func list(_ rows: String) -> String { #"{"data":\#(rows),"pagination":{"has_more":false},\#(meta)}"# }
    private static func object(_ data: String) -> String {
        #"{"data":\#(data),"pagination":{"has_more":false,"cursor":null},\#(meta)}"#
    }

    private static let showRow = #"{"entity_type":"feed","entity_id":"\#(showGuid)","quality_score":95,"rank":-6.1,"#
        + #""title":"\#(showTitle)","release_artist":"Test Host","release_artist_source":"itunes_author","#
        + #""episode_count":1,"medium":"podcast"}"#
    private static let episodeRow = #"{"entity_type":"track","entity_id":"\#(episodeGuid)","quality_score":70,"#
        + #""rank":-7.2,"feed_guid":"\#(showGuid)","href":"/podcast/v1/feeds/\#(showGuid)/tracks/\#(episodeGuid)","#
        + #""title":"\#(episodeTitle)","feed_title":"\#(showTitle)","pub_date":1694656819,"track_artist":"Test Host"}"#
    private static let recentShow = #"{"feed_guid":"\#(showGuid)","title":"\#(showTitle)","#
        + #""feed_url":"https://feed.invalid/rss","copy_count":0,"created_at":0,"updated_at":0,"explicit":false}"#
    private static let shortRecentShow = #"{"feed_guid":"\#(shortShowGuid)","title":"\#(shortShowTitle)","#
        + #""feed_url":"https://feed.invalid/short.rss","copy_count":0,"created_at":0,"updated_at":0,"explicit":false}"#
    private static let show = #"{"feed_guid":"\#(showGuid)","title":"\#(showTitle)","feed_url":"https://feed.invalid/rss","#
        + #""copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"raw_medium":"podcast","#
        + #""release_artist":"Test Host","release_artist_source":"itunes_author","#
        + #""tracks":[{"track_guid":"\#(episodeGuid)","title":"\#(episodeTitle)"}]}"#
    private static let episode = #"{"feed_guid":"\#(showGuid)","track_guid":"\#(episodeGuid)","title":"\#(episodeTitle)","#
        + #""feed_title":"\#(showTitle)","created_at":0,"updated_at":0,"explicit":false,"track_artist":"Test Host","#
        + #""duration_secs":600,"enclosure_url":"https://audio.invalid/episode.mp3"}"#
}
