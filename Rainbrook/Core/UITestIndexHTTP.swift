import Foundation
import MusicIndexFFI
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The fixed index answers of the UI tests (musicindex ADR 0149, Search finds podcasts). A debug build uses it with
/// the test data of `UITestLaunchData`. It answers only the search requests, the newest shows and the pages of one show
/// and one episode on `UITestLaunchData.indexBase`. Each other request fails as a read of the `.invalid` host fails, so
/// the other screens stay as the audit baseline gives them.
///
/// With `browseReleases`, it also answers the newest releases and the page of each of them. Only the UI test of Back in
/// the browse tab Releases uses them, so the audit of the other screens does not change.
///
/// With `artistDownloads`, it gives the node capabilities and the two releases of the test artist.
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
    /// The first newest releases of the browse tab Releases. They give two rows of tiles, so the UI test can tap the
    /// left tile of a row and examine the screen after Back.
    public static let browseReleaseTitles = ["Browse Release A", "Browse Release B", "Browse Release C",
                                             "Browse Release D"]
    /// The browse tab Releases has this number of releases in pages of `browseReleasePageSize`. The UI test of the
    /// page loads finds that no page loads with no scroll.
    public static let browseReleaseCount = 200
    public static let browseReleasePageSize = 20
    /// The title of the release at `index`: the names of `browseReleaseTitles`, then "Browse Release 5" and up.
    public static func browseReleaseTitle(_ index: Int) -> String {
        index < browseReleaseTitles.count ? browseReleaseTitles[index] : "Browse Release \(index + 1)"
    }
    static func browseReleaseGuid(_ index: Int) -> String {
        let digits = String(300 + index)
        return "a1a1a1a1-0000-4000-8000-" + String(repeating: "0", count: 12 - digits.count) + digits
    }

    public let noPodcasts: Bool
    public let browseReleases: Bool
    public let artistDownloads: Bool
    public let newItems: Bool
    public let animatedCover: Bool
    public let singles: Bool
    public let explicitTrack: Bool
    public let liveReminders: Bool

    static let cedarFeedGuid = "a1a1a1a1-0000-4000-8000-000000000801"
    static let cedarItemGuid = "a1a1a1a1-0000-4000-8000-000000000811"
    static let cedarTitle = "Cedar Signal"
    static let quietShowGuid = "a1a1a1a1-0000-4000-8000-000000000807"
    static let quietShowTitle = "Quiet Harbor Talk"
    static let showLiveItemGuid = "a1a1a1a1-0000-4000-8000-000000000821"
    public static let remindersPushBase = "https://push.invalid"

    public init(noPodcasts: Bool = false, browseReleases: Bool = false, artistDownloads: Bool = false,
                newItems: Bool = false, animatedCover: Bool = false, singles: Bool = false, explicitTrack: Bool = false,
                liveReminders: Bool = false) {
        self.noPodcasts = noPodcasts
        self.browseReleases = browseReleases
        self.artistDownloads = artistDownloads
        self.newItems = newItems
        self.animatedCover = animatedCover
        self.singles = singles
        self.explicitTrack = explicitTrack
        self.liveReminders = liveReminders
    }

    public func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        if noPodcasts, url.path == "/v1/live-items" { try await Task.sleep(for: Self.liveDelay) }
        guard let answer = Self.answer(url, noPodcasts: noPodcasts, browseReleases: browseReleases,
                                       artistDownloads: artistDownloads, newItems: newItems, animatedCover: animatedCover,
                                       singles: singles, explicitTrack: explicitTrack, liveReminders: liveReminders) else {
            throw URLError(.cannotFindHost)
        }
        return (answer.status, nil, Data(answer.body.utf8))
    }

    public func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.cannotFindHost)
    }

    /// The status and the body for `url`, or nil for a request that fails.
    static func answer(_ url: URL, noPodcasts: Bool = false,
                       browseReleases: Bool = false, artistDownloads: Bool = false, newItems: Bool = false,
                       animatedCover: Bool = false, singles: Bool = false, explicitTrack: Bool = false,
                       liveReminders: Bool = false,
                       now: Date = Date(), timeZone: TimeZone = .current) -> (status: Int, body: String)? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              "\(components.scheme ?? "")://\(components.host ?? "")" == UITestLaunchData.indexBase else { return nil }
        let query = components.queryItems?.first { $0.name == "q" }?.value
        if liveReminders, let body = liveRemindersAnswer(components, now: now, timeZone: timeZone) {
            return (200, body)
        }
        if noPodcasts {
            if components.path.hasPrefix("/podcast/v1/") { return (404, "") }
            if components.path == "/v1/live-items" { return (200, list("[]")) }
        }
        if singles, let answer = UITestSingles.answer(components) { return (200, answer) }
        if newItems, let answer = newItemsAnswer(path: components.path) { return (200, answer) }
        if animatedCover, let answer = releaseAnswer(UITestLaunchData.animatedRelease, path: components.path) {
            return (200, answer)
        }
        if explicitTrack, let answer = releaseAnswer(UITestLaunchData.explicitRelease, path: components.path) {
            return (200, answer)
        }
        switch components.path {
        case "/v1/node/capabilities" where artistDownloads:
            return (200, #"{"capabilities":["artist_newest","artist_role_filter","artist_row_release_artist"]}"#)
        case "/v1/feeds/recent" where artistDownloads && components.queryItems?.contains(
            URLQueryItem(name: "artist_key", value: "test artist")
        ) == true:
            let rows = UITestLaunchData.artistReleases.map { release in
                #"{"feed_guid":"\#(release.feedGuid)","title":"\#(release.title)","#
                    + #""feed_url":"https://feed.invalid/\#(release.feedGuid).rss","copy_count":0,"created_at":0,"updated_at":0,"#
                    + #""explicit":false,"raw_medium":"music","episode_count":1}"#
            }
            return (200, list("[\(rows.joined(separator: ","))]"))
        case "/v1/search":
            return (200, list("[]"))
        case "/podcast/v1/search":
            if query == noPodcastQuery { return (404, "") }
            return (200, list(query == podcastQuery ? "[\(showRow),\(episodeRow)]" : "[]"))
        case "/podcast/v1/feeds/recent":
            return (200, list("[\(recentShow),\(shortRecentShow)]"))
        case "/v1/feeds/recent" where browseReleases:
            let cursor = components.queryItems?.first { $0.name == "cursor" }?.value
            return (200, releasePage(from: cursor.flatMap(Int.init) ?? 0))
        case let path where browseReleases && path.hasPrefix("/v1/feeds/"):
            let guid = String(path.dropFirst("/v1/feeds/".count))
            guard let index = (0..<browseReleaseCount).first(where: { browseReleaseGuid($0) == guid }) else { return nil }
            return (200, object(release(index)))
        case "/podcast/v1/feeds/\(showGuid)":
            return (200, object(show))
        case "/podcast/v1/feeds/\(showGuid)/tracks/\(episodeGuid)":
            return (200, object(episode))
        default:
            return nil
        }
    }

    /// The answers of the page of `release` and of each of its tracks.
    private static func releaseAnswer(_ release: LibraryRelease, path: String) -> String? {
        let feedPath = "/v1/feeds/\(release.feedGuid)"
        let image = release.artworkUrl ?? ""
        let items = release.tracks.map { track in
            #"{"feed_guid":"\#(release.feedGuid)","track_guid":"\#(track.trackGuid)","title":"\#(track.title)","#
                + #""feed_title":"\#(release.title)","created_at":0,"updated_at":0,"explicit":\#(track.isExplicit),"#
                + #""track_artist":"\#(track.artist)","duration_secs":225,"image_url":"\#(image)","#
                + #""enclosure_url":"\#(track.audioUrl)"}"#
        }
        if path == feedPath {
            return object(
                #"{"feed_guid":"\#(release.feedGuid)","title":"\#(release.title)","#
                    + #""feed_url":"https://feed.invalid/\#(release.feedGuid).rss","copy_count":0,"created_at":0,"updated_at":0,"#
                    + #""explicit":false,"raw_medium":"music","release_kind":"album","release_artist":"\#(release.artist)","#
                    + #""release_artist_source":"itunes_author","image_url":"\#(image)","episode_count":\#(items.count),"#
                    + #""tracks":[\#(items.joined(separator: ","))]}"#
            )
        }
        return zip(release.tracks, items).first { path == "\(feedPath)/tracks/\($0.0.trackGuid)" }.map { object($0.1) }
    }

    private static func liveRemindersAnswer(_ url: URLComponents, now: Date, timeZone: TimeZone) -> String? {
        switch url.path {
        case "/.well-known/musicindex.json":
            return #"{"version":1,"index":"\#(UITestLaunchData.indexBase)","push":"\#(remindersPushBase)"}"#
        case "/v1/feeds/\(cedarFeedGuid)":
            let item = reminderItem(guid: cedarItemGuid, title: "Needle & Pine", start: nil)
            return object(#"{"feed_guid":"\#(cedarFeedGuid)","title":"\#(cedarTitle)","#
                          + #""feed_url":"https://feed.invalid/cedar.rss","copy_count":0,"created_at":0,"updated_at":0,"#
                          + #""explicit":false,"raw_medium":"music","tracks":[],"live_items":[\#(item)]}"#)
        case "/podcast/v1/feeds/\(showGuid)":
            let item = reminderItem(guid: showLiveItemGuid, title: "Homegrown Test Show 24 Hour Livestream", start: nil)
            return object(show.dropLast() + #","live_items":[\#(item)]}"#)
        case "/podcast/v1/feeds/\(shortShowGuid)":
            return podcastFeed(guid: shortShowGuid, title: shortShowTitle,
                               liveItem: reminderItem(guid: reminderGuid(822), title: "Weekly Livestream",
                                                      start: now.addingTimeInterval(40 * 60)))
        case "/podcast/v1/feeds/\(quietShowGuid)":
            // The link gives the page an Information button. The UI test waits for it as the sign of the feed answer.
            return podcastFeed(guid: quietShowGuid, title: quietShowTitle, liveItem: "", links: supportLink)
        case "/podcast/v1/live-items":
            switch url.queryItems?.first(where: { $0.name == "view" })?.value {
            case "now":
                return list("[" + reminderRow(feedGuid: showGuid, feed: showTitle, guid: showLiveItemGuid,
                                              title: "Homegrown Test Show 24 Hour Livestream") + "]")
            case "upcoming":
                return list("[" + [
                    reminderRow(feedGuid: shortShowGuid, feed: shortShowTitle, guid: reminderGuid(822),
                                title: "Weekly Livestream", start: now.addingTimeInterval(40 * 60)),
                    reminderRow(feedGuid: reminderGuid(806), feed: "The Long Evening Conversation Show",
                                guid: reminderGuid(823), title: "The Long Evening Conversation, Episode 165",
                                start: now.addingTimeInterval(26 * 60 * 60), explicit: true)
                ].joined(separator: ",") + "]")
            default:
                return nil
            }
        case "/v1/live-items":
            let view = url.queryItems?.first { $0.name == "view" }?.value
            let rows: [String]
            switch view {
            case "now":
                rows = [
                    reminderRow(feedGuid: cedarFeedGuid, feed: cedarTitle, guid: cedarItemGuid, title: "Needle & Pine"),
                    reminderRow(feedGuid: reminderGuid(802), feed: "Juniper Room Radio",
                                guid: reminderGuid(812), title: "Side Street Stereo")
                ]
            case "upcoming":
                var calendar = Calendar(identifier: .gregorian)
                calendar.timeZone = timeZone
                let today = calendar.startOfDay(for: now)
                let tomorrow = calendar.date(byAdding: .day, value: 1, to: today)!
                let sixthDay = calendar.date(byAdding: .day, value: 6, to: today)!
                rows = [
                    reminderRow(feedGuid: reminderGuid(803), feed: "Homegrown Hits Radio",
                                guid: reminderGuid(813), title: "Homegrown Hits", start: now.addingTimeInterval(40 * 60)),
                    reminderRow(feedGuid: reminderGuid(804), feed: "Maple Loft Radio",
                                guid: reminderGuid(814), title: "The Sunday Groove",
                                start: calendar.date(bySettingHour: 18, minute: 0, second: 0, of: tomorrow)),
                    reminderRow(feedGuid: reminderGuid(805), feed: "North Window FM",
                                guid: reminderGuid(815), title: "Midnight on Vinyl",
                                start: calendar.date(bySettingHour: 21, minute: 0, second: 0, of: sixthDay))
                ]
            case "all" where url.queryItems?.contains(URLQueryItem(name: "status", value: "ended")) == true:
                rows = []
            default:
                return nil
            }
            return list("[\(rows.joined(separator: ","))]")
        default:
            return nil
        }
    }

    private static let supportLink = #"{"entity_id":"quiet","entity_type":"feed","extraction_path":"funding","#
        + #""link_type":"funding","observed_at":0,"position":0,"source":"rss","url_scheme_added":false,"#
        + #""url":"https://support.invalid","label":"Support"}"#

    private static func podcastFeed(guid: String, title: String, liveItem: String, links: String = "") -> String {
        object(#"{"feed_guid":"\#(guid)","title":"\#(title)","feed_url":"https://feed.invalid/\#(guid).rss","#
               + #""copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"raw_medium":"podcast","tracks":[],"#
               + #""source_links":[\#(links)],"live_items":[\#(liveItem)]}"#)
    }

    private static func reminderGuid(_ suffix: Int) -> String { "a1a1a1a1-0000-4000-8000-000000000\(suffix)" }

    private static func reminderItem(guid: String, title: String, start: Date?, explicit: Bool = false) -> String {
        let schedule = start.map { #""scheduled_start":\#(Int64($0.timeIntervalSince1970)),"# }
            ?? #""enclosure_url":"https://live.invalid/stream","enclosure_type":"audio/mpeg","#
        let status = start == nil ? "live" : "pending"
        return #"{"live_item_guid":"\#(guid)","title":"\#(title)","status":"\#(status)","#
            + schedule + #""confirming_relay":false,"explicit":\#(explicit),"link_scheme_added":false,"#
            + #""in_now_view":\#(start == nil),"in_upcoming_view":\#(start != nil),"alternate_enclosures":[],"live_values":[]}"#
    }

    private static func reminderRow(feedGuid: String, feed: String, guid: String, title: String,
                                    start: Date? = nil, explicit: Bool = false) -> String {
        let item = reminderItem(guid: guid, title: title, start: start, explicit: explicit)
        return #"{"feed_guid":"\#(feedGuid)","feed_title":"\#(feed)","# + item.dropFirst()
    }

    private static func newItemsAnswer(path: String) -> String? {
        let releases = UITestLaunchData.newItemReleases
        if path == "/v1/feeds/by-name" { return list("[\(releases.map(newRelease).joined(separator: ","))]") }
        if path == "/v1/live-items" { return list("[]") }
        for release in releases {
            let feedPath = "/v1/feeds/\(release.feedGuid)"
            if path == feedPath { return object(newRelease(release)) }
            for track in release.tracks where path == "\(feedPath)/tracks/\(track.trackGuid)" {
                return object(
                    #"{"feed_guid":"\#(release.feedGuid)","track_guid":"\#(track.trackGuid)","title":"\#(track.title)","#
                        + #""feed_title":"\#(release.title)","created_at":0,"updated_at":0,"explicit":false,"#
                        + #""track_artist":"\#(UITestLaunchData.newArtist)","duration_secs":225,"#
                        + #""enclosure_url":"https://test-track.invalid/track.mp3"}"#
                )
            }
        }
        return nil
    }

    private static func newRelease(_ release: LibraryRelease) -> String {
        let tracks = release.tracks.map { track in
            #"{"track_guid":"\#(track.trackGuid)","title":"\#(track.title)"}"#
        }.joined(separator: ",")
        return #"{"feed_guid":"\#(release.feedGuid)","title":"\#(release.title)","#
            + #""feed_url":"https://feed.invalid/\#(release.feedGuid).rss","copy_count":0,"created_at":0,"updated_at":0,"#
            + #""explicit":false,"raw_medium":"music","release_kind":"album","release_artist":"\#(release.artist)","#
            + #""release_artist_source":"itunes_author","episode_count":\#(release.tracks.count),"tracks":[\#(tracks)]}"#
    }

    private static let meta = #""meta":{"api_version":"1","node_pubkey":"ui-test"}"#
    private static func list(_ rows: String) -> String { #"{"data":\#(rows),"pagination":{"has_more":false},\#(meta)}"# }
    /// One page of the newest releases. The cursor is the index of the first release of the next page.
    private static func releasePage(from start: Int) -> String {
        let end = min(start + browseReleasePageSize, browseReleaseCount)
        let rows = (start..<end).map(recentRelease).joined(separator: ",")
        let pagination = end < browseReleaseCount ? #"{"has_more":true,"cursor":"\#(end)"}"# : #"{"has_more":false}"#
        return #"{"data":[\#(rows)],"pagination":\#(pagination),\#(meta)}"#
    }
    private static func object(_ data: String) -> String {
        #"{"data":\#(data),"pagination":{"has_more":false,"cursor":null},\#(meta)}"#
    }

    private static let showRow = #"{"entity_type":"feed","entity_id":"\#(showGuid)","quality_score":95,"rank":-6.1,"#
        + #""title":"\#(showTitle)","release_artist":"Test Host","release_artist_source":"itunes_author","#
        + #""episode_count":1,"medium":"podcast"}"#
    private static let episodeRow = #"{"entity_type":"track","entity_id":"\#(episodeGuid)","quality_score":70,"#
        + #""rank":-7.2,"feed_guid":"\#(showGuid)","href":"/podcast/v1/feeds/\#(showGuid)/tracks/\#(episodeGuid)","#
        + #""title":"\#(episodeTitle)","feed_title":"\#(showTitle)","pub_date":1694692800,"track_artist":"Test Host"}"#
    private static let recentShow = #"{"feed_guid":"\#(showGuid)","title":"\#(showTitle)","#
        + #""feed_url":"https://feed.invalid/rss","copy_count":0,"created_at":0,"updated_at":0,"explicit":false}"#
    private static let shortRecentShow = #"{"feed_guid":"\#(shortShowGuid)","title":"\#(shortShowTitle)","#
        + #""feed_url":"https://feed.invalid/short.rss","copy_count":0,"created_at":0,"updated_at":0,"explicit":false}"#
    private static func recentRelease(_ index: Int) -> String {
        #"{"feed_guid":"\#(browseReleaseGuid(index))","title":"\#(browseReleaseTitle(index))","#
            + #""feed_url":"https://feed.invalid/release\#(index).rss","copy_count":0,"created_at":0,"updated_at":0,"#
            + #""explicit":false,"raw_medium":"music","episode_count":10}"#
    }
    private static func release(_ index: Int) -> String {
        #"{"feed_guid":"\#(browseReleaseGuid(index))","title":"\#(browseReleaseTitle(index))","#
            + #""feed_url":"https://feed.invalid/release\#(index).rss","copy_count":0,"created_at":0,"updated_at":0,"#
            + #""explicit":false,"raw_medium":"music","release_artist":"Test Artist","#
            + #""release_artist_source":"itunes_author","tracks":[]}"#
    }
    private static let show = #"{"feed_guid":"\#(showGuid)","title":"\#(showTitle)","feed_url":"https://feed.invalid/rss","#
        + #""copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"raw_medium":"podcast","#
        + #""release_artist":"Test Host","release_artist_source":"itunes_author","#
        + #""tracks":[{"track_guid":"\#(episodeGuid)","title":"\#(episodeTitle)"}]}"#
    private static let episode = #"{"feed_guid":"\#(showGuid)","track_guid":"\#(episodeGuid)","title":"\#(episodeTitle)","#
        + #""feed_title":"\#(showTitle)","created_at":0,"updated_at":0,"explicit":false,"track_artist":"Test Host","#
        + #""pub_date":1694692800,"duration_secs":600,"enclosure_url":"https://audio.invalid/episode.mp3"}"#
}
