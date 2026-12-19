import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The fixed index answers of the UI tests (musicindex ADR 0149, Search finds podcasts). A debug build uses it with
/// the test data of `UITestLaunchData`. It answers only the search requests and the pages of one show and one episode
/// on `UITestLaunchData.indexBase`. Each other request fails as a read of the `.invalid` host fails, so the other
/// screens stay as the audit baseline gives them.
public struct UITestIndexHTTP: MusicIndexHTTP {
    /// The text that finds the test show and its episode.
    public static let podcastQuery = "homegrown"
    /// The text for which the podcast path gives 404, as a node with no group `podcast` gives (R-PODSEARCH-2).
    public static let noPodcastQuery = "nopodcast"
    public static let showGuid = "a1a1a1a1-0000-4000-8000-000000000201"
    public static let episodeGuid = "a1a1a1a1-0000-4000-8000-000000000202"
    public static let showTitle = "Homegrown Test Show"
    public static let episodeTitle = "Homegrown Test Episode"

    public init() {}

    public func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        guard let answer = Self.answer(url) else { throw URLError(.cannotFindHost) }
        return (answer.status, nil, Data(answer.body.utf8))
    }

    public func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.cannotFindHost)
    }

    /// The status and the body for `url`, or nil for a request that fails.
    static func answer(_ url: URL) -> (status: Int, body: String)? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              "\(components.scheme ?? "")://\(components.host ?? "")" == UITestLaunchData.indexBase else { return nil }
        let query = components.queryItems?.first { $0.name == "q" }?.value
        switch components.path {
        case "/v1/search":
            return (200, list("[]"))
        case "/podcast/v1/search":
            if query == noPodcastQuery { return (404, "") }
            return (200, list(query == podcastQuery ? "[\(showRow),\(episodeRow)]" : "[]"))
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
    private static let show = #"{"feed_guid":"\#(showGuid)","title":"\#(showTitle)","feed_url":"https://feed.invalid/rss","#
        + #""copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"raw_medium":"podcast","#
        + #""release_artist":"Test Host","release_artist_source":"itunes_author","#
        + #""tracks":[{"track_guid":"\#(episodeGuid)","title":"\#(episodeTitle)"}]}"#
    private static let episode = #"{"feed_guid":"\#(showGuid)","track_guid":"\#(episodeGuid)","title":"\#(episodeTitle)","#
        + #""feed_title":"\#(showTitle)","created_at":0,"updated_at":0,"explicit":false,"track_artist":"Test Host","#
        + #""duration_secs":600,"enclosure_url":"https://audio.invalid/episode.mp3"}"#
}
