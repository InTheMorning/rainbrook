// Fixtures copied from stophammer docs/API.md at commit cf56387.
// recent-feeds.json and by-name-feeds.json are made from the §4 envelope (lines 859–869) and the feed response (lines 961–989).
// They contain two top-level feed rows. by-name-feeds.json adds sort_name from the row definition at lines 1629–1633.
// track.json is the GET /v1/tracks/{guid} example (line 2239). The API.md text has "payment_routes": [...], which is
// not valid JSON. The fixture has an empty list there.
import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class MusicIndexAPITests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors/musicindex")!
        return try Data(contentsOf: url)
    }

    func testPrivateKeysNeverReachHTTP() async throws {
        let http = FakeMusicIndexHTTP(Array(repeating: response(status: 200, body: "{}"), count: 5))
        let client = MusicIndexClient(http: http)
        let routes: [MusicIndexRoute] = [
            .feed(guid: "private:feed"),
            .track(feedGuid: "private:feed", trackGuid: "track"),
            .trackValue(feedGuid: "feed", trackGuid: "private:track"),
            .feedsByName(artistKey: "private:artist"),
            .recentFeeds(artistKey: "private:artist")
        ]
        for route in routes {
            do {
                let _: FeedResponse = try await client.object(route, now: 0)
                XCTFail("A private key must not reach HTTP")
            } catch { XCTAssertEqual(error as? MusicIndexError, .privateItem) }
        }
        let calls = await http.callCount()
        XCTAssertEqual(calls, 0)
    }

    func testSearchTextWithPrivateWordReachesHTTP() async throws {
        let http = FakeMusicIndexHTTP([response(status: 200, body: "{}")])
        let client = MusicIndexClient(http: http)
        let route = MusicIndexRoute.search(entity: .feed, request: SearchRequest(q: "private:", params: []))
        XCTAssertFalse(route.holdsPrivateKey)
        do { let _: FeedResponse = try await client.object(route, now: 0) }
        catch { XCTAssertNotEqual(error as? MusicIndexError, .privateItem) }
        let calls = await http.callCount()
        XCTAssertEqual(calls, 1)
    }

    func testDocumentedResponsesDecode() throws {
        let live = try JSONDecoder().decode(MusicIndexPage<LiveItemRow>.self, from: fixture("live-items"))
        XCTAssertEqual(live.rows.first?.title, "Tonight's Listening Party")
        XCTAssertEqual(live.rows.first?.enclosureURL, "https://stream.example.com/live.mp3")

        let search = try JSONDecoder().decode(MusicIndexPage<SearchRow>.self, from: fixture("search"))
        XCTAssertEqual(search.rows.first?.title, "Album Title")
        XCTAssertEqual(search.rows.first?.entityType, "feed")

        let names = try JSONDecoder().decode(MusicIndexPage<ArtistNameRow>.self, from: fixture("artist-names"))
        XCTAssertEqual(names.rows.first?.kind, "name")
        XCTAssertEqual(names.rows.first?.sortName, "a sorted artist")

        let feed = try JSONDecoder().decode(MusicIndexObject<FeedResponse>.self, from: fixture("feed")).data
        XCTAssertEqual(feed.title, "Feed Title")
        XCTAssertEqual(feed.tracks?.first?.title, "Track")
        XCTAssertEqual(feed.sourceLinks?.count, 2)
        XCTAssertEqual(feed.fundingLinks, [.init(url: "https://artist.example.com/donate", label: "Support the artist", shownText: "Support the artist")])
        XCTAssertEqual(feed.websiteURL?.absoluteString, "https://artist.example.com")
        XCTAssertEqual(feed.npub, "npub1...")

        let recent = try JSONDecoder().decode(MusicIndexPage<FeedSummaryRow>.self, from: fixture("recent-feeds"))
        XCTAssertEqual(recent.rows.count, 2)
        XCTAssertEqual(recent.rows.first?.title, "Feed Title")

        let byName = try JSONDecoder().decode(MusicIndexPage<FeedSummaryRow>.self, from: fixture("by-name-feeds"))
        XCTAssertEqual(byName.rows.count, 2)
        XCTAssertEqual(byName.rows.last?.sortName, "second feed")

        let track = try JSONDecoder().decode(MusicIndexObject<TrackResponse>.self, from: fixture("track")).data
        XCTAssertEqual(track.title, "Track Title")
        XCTAssertEqual(track.enclosureURL, "https://example.com/track.mp3")
    }

    func testSearchDecodesReleaseKindAndMedium() throws {
        // Stophammer docs/API.md at cf56387 defines these optional search summary fields.
        let data = Data(#"{"entity_type":"feed","entity_id":"feed-guid","title":"Album Title","release_kind":"ep","medium":"music"}"#.utf8)
        let row = try JSONDecoder().decode(SearchRow.self, from: data)
        XCTAssertEqual(row.releaseKind, "ep")
        XCTAssertEqual(row.medium, "music")
        let missing = try JSONDecoder().decode(MusicIndexPage<SearchRow>.self, from: fixture("search"))
        XCTAssertNil(missing.rows.first?.releaseKind)
        XCTAssertNil(missing.rows.first?.medium)
    }

    func testLiveItemAllowsNullEnclosureURL() throws {
        let data = Data(#"{"data":[{"feed_guid":"f","live_item_guid":"l","title":"Show","status":"live","enclosure_url":null}],"pagination":{"cursor":null,"has_more":false}}"#.utf8)
        let page = try JSONDecoder().decode(MusicIndexPage<LiveItemRow>.self, from: data)
        XCTAssertNil(page.rows.first?.enclosureURL)
    }

    func testRecentFeedsWithoutArtistKey() {
        let url = MusicIndexRoute.recentFeeds(artistKey: nil).url(
            base: URL(string: "https://api.musicindex.org")!, cursor: nil
        )
        XCTAssertEqual(url.path, "/v1/feeds/recent")
        XCTAssertTrue((URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []).isEmpty)
    }

    func testRouteURLs() throws {
        let base = URL(string: "https://api.musicindex.org")!
        func query(_ route: MusicIndexRoute, cursor: String? = nil) -> (String, [String: String]) {
            let url = route.url(base: base, cursor: cursor)
            let values = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            return (url.path, Dictionary(uniqueKeysWithValues: values.map { ($0.name, $0.value!) }))
        }
        XCTAssertEqual(query(.liveItems(view: .now)).0, "/v1/live-items")
        XCTAssertEqual(query(.liveItems(view: .upcoming)).1["view"], "upcoming")
        XCTAssertEqual(query(.liveItems(view: .allEnded)).1, ["view": "all", "status": "ended"])
        let request = SearchRequest(q: "blue sky", params: [SearchParam(name: "kind", value: "single")])
        XCTAssertEqual(query(.search(entity: .feed, request: request)).1,
                       ["q": "blue sky", "type": "feed", "kind": "single"])
        XCTAssertEqual(query(.search(entity: .track, request: request)).1["type"], "track")
        XCTAssertEqual(query(.search(entity: .publisher, request: request)).1["type"], "publisher")
        XCTAssertEqual(query(.artistNames(from: "Mara")).1["from"], "Mara")
        XCTAssertEqual(query(.feed(guid: "feed-id")).1["include"], "tracks,remote_items,publisher,source_links,source_ids")
        XCTAssertEqual(query(.feedsByName(artistKey: "artist-key")).1["artist_key"], "artist-key")
        XCTAssertEqual(query(.recentFeeds(artistKey: "artist-key")).1["artist_key"], "artist-key")
        XCTAssertEqual(query(.track(feedGuid: "f", trackGuid: "t")).0, "/v1/feeds/f/tracks/t")
        XCTAssertEqual(query(.liveItems(view: .now), cursor: "next").1["cursor"], "next")
    }

    func testAllFollowsCursorAcrossEmptyPageAndStopsAtTenPages() async throws {
        let threePages = (1...3).map { index in
            response(status: 200, body: #"{"data":[{"value":\#(index)}],"pagination":{"cursor":\#(index < 3 ? "\"c\(index + 1)\"" : "null"),"has_more":\#(index < 3)}}"#)
        }
        let http = FakeMusicIndexHTTP(threePages)
        let client = MusicIndexClient(http: http)
        let rows: [ValueRow] = try await client.all(.artistNames(from: "a"), now: 0)
        XCTAssertEqual(rows.map(\.value), [1, 2, 3])
        let threePageCalls = await http.callCount()
        XCTAssertEqual(threePageCalls, 3)

        let emptyMiddle = FakeMusicIndexHTTP([
            response(status: 200, body: #"{"data":[{"value":1}],"pagination":{"cursor":"c2","has_more":true}}"#),
            response(status: 200, body: #"{"data":[],"pagination":{"cursor":"c3","has_more":true}}"#),
            response(status: 200, body: #"{"data":[{"value":3}],"pagination":{"cursor":null,"has_more":false}}"#)
        ])
        let emptyClient = MusicIndexClient(http: emptyMiddle)
        let values: [ValueRow] = try await emptyClient.all(.artistNames(from: "a"), now: 0)
        XCTAssertEqual(values.map(\.value), [1, 3])

        let ten = FakeMusicIndexHTTP((1...11).map { _ in
            response(status: 200, body: #"{"data":[],"pagination":{"cursor":"more","has_more":true}}"#)
        })
        let tenClient = MusicIndexClient(http: ten)
        let _: [ValueRow] = try await tenClient.all(.artistNames(from: "a"), now: 0)
        let tenPageCalls = await ten.callCount()
        XCTAssertEqual(tenPageCalls, 10)
    }

    func test429StopsEveryReadUntilRetryTime() async throws {
        let http = FakeMusicIndexHTTP([
            response(status: 429, retryAfter: "12"),
            response(status: 200, body: #"{"data":{"feed_guid":"f","title":"Feed"}}"#)
        ])
        let client = MusicIndexClient(http: http)
        do {
            let _: FeedResponse = try await client.object(.feed(guid: "f"), now: 100)
            XCTFail("Expected 429 stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 112)) }
        do {
            let _: [LiveItemRow] = try await client.all(.liveItems(view: .now), now: 111)
            XCTFail("Expected active stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 112)) }
        let callsDuringStop = await http.callCount()
        XCTAssertEqual(callsDuringStop, 1)

        let feed: FeedResponse = try await client.object(.feed(guid: "f"), now: 112)
        XCTAssertEqual(feed.feedGuid, "f")
        let callsAtLimit = await http.callCount()
        XCTAssertEqual(callsAtLimit, 2)

        let fallback = FakeMusicIndexHTTP([response(status: 429, retryAfter: nil)])
        let fallbackClient = MusicIndexClient(http: fallback)
        do {
            let _: FeedResponse = try await fallbackClient.object(.feed(guid: "f"), now: 50)
            XCTFail("Expected fallback stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 80)) }
    }

    func testStatusAndDecodeErrors() async throws {
        let statusClient = MusicIndexClient(http: FakeMusicIndexHTTP([response(status: 500)]))
        do {
            let _: FeedResponse = try await statusClient.object(.feed(guid: "f"), now: 0)
            XCTFail("Expected status error")
        } catch { XCTAssertEqual(error as? MusicIndexError, .status(500)) }

        let decodeClient = MusicIndexClient(http: FakeMusicIndexHTTP([response(status: 200, body: "not json")]))
        do {
            let _: FeedResponse = try await decodeClient.object(.feed(guid: "f"), now: 0)
            XCTFail("Expected decode error")
        } catch { XCTAssertEqual(error as? MusicIndexError, .decode) }
    }

    private func response(status: Int, retryAfter: String? = nil, body: String = "") -> FakeMusicIndexHTTP.Answer {
        .init(status: status, retryAfter: retryAfter, body: Data(body.utf8))
    }
}

private struct ValueRow: Decodable, Sendable { let value: Int }

actor FakeMusicIndexHTTP: MusicIndexHTTP {
    struct Answer: Sendable { let status: Int; let retryAfter: String?; let body: Data }
    private var answers: [Answer]
    private var calls = 0
    private var urls: [URL] = []
    init(_ answers: [Answer]) { self.answers = answers }
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        calls += 1
        urls.append(url)
        let answer = answers.removeFirst()
        return (answer.status, answer.retryAfter, answer.body)
    }
    func callCount() -> Int { calls }
    func requestedURLs() -> [URL] { urls }
}

extension MusicIndexAPITests {
    // ADR 0036 §The value of an on-demand item item 5.
    func testTrackValueRouteAndLiveFixture() throws {
        let url = MusicIndexRoute.trackValue(feedGuid: "feed", trackGuid: "track")
            .url(base: URL(string: "https://api.musicindex.org")!, cursor: nil)
        XCTAssertEqual(url.path, "/v1/feeds/feed/tracks/track")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
                       [URLQueryItem(name: "include", value: "payment_routes")])
        let track = try JSONDecoder().decode(MusicIndexObject<TrackResponse>.self, from: fixture("track-payment-routes")).data
        XCTAssertEqual(track.paymentRoutes?.count, 1)
        XCTAssertEqual(track.paymentRoutes?.first?.routeType, "node")
        XCTAssertEqual(track.paymentRoutes?.first?.split, 100)
        XCTAssertEqual(track.paymentRoutes?.first?.fee, false)
    }
}

extension MusicIndexAPITests {
    func testSearchRolesDecode() throws {
        let page = try JSONDecoder().decode(MusicIndexPage<SearchRow>.self, from: fixture("search"))
        XCTAssertEqual(page.rows.first { $0.entityType == "publisher" }?.agreedRoles, ["label"])
    }

    func testCapabilitiesRouteAndOptions() async throws {
        let http = FakeMusicIndexHTTP([
            response(status: 200, body: #"{"capabilities":["search_exclusion_only","search_medium","search_role_filter"]}"#),
            response(status: 200, body: #"{"capabilities":["search_medium"]}"#),
            response(status: 503, body: ""),
            response(status: 200, body: "{}")
        ])
        let client = MusicIndexClient(http: http)
        let enabled = await NodeCapabilities.read(client: client, now: 0)
        XCTAssertEqual(enabled, SearchPlanOptions(
            sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true
        ))
        let partial = await NodeCapabilities.read(client: client, now: 1)
        XCTAssertEqual(partial, SearchPlanOptions(
            sendExclusionsOnly: false, searchMedium: true, searchRoleFilter: false
        ))
        for now in [2.0, 3.0] {
            let disabled = await NodeCapabilities.read(client: client, now: now)
            XCTAssertEqual(disabled, SearchPlanOptions(
                sendExclusionsOnly: false, searchMedium: false, searchRoleFilter: false
            ))
        }
        let urls = await http.requestedURLs()
        XCTAssertTrue(urls.allSatisfy { $0.path == "/v1/node/capabilities" })
    }
}

extension MusicIndexAPITests {
    func testFundingLinksSortFilterAndLimit() throws {
        let data = Data(#"""
        {"feed_guid":"f","title":"Feed","source_links":[
          {"position":5,"link_type":"funding","url":"https://five.example","label":"Five","source":"podcast_funding"},
          {"position":3,"link_type":"funding","url":"https://three.example","label":null},
          {"position":0,"link_type":"website","url":"https://site.example","label":null},
          {"position":1,"link_type":"funding","url":"ftp://invalid.example","label":null},
          {"position":2,"link_type":"funding","url":"http://two.example","label":"Two"}
        ],"source_ids":[
          {"position":2,"scheme":"nostr_npub","value":"npubSecond","observed_at":10},
          {"position":0,"scheme":"other","value":"other"},
          {"position":1,"scheme":"nostr_npub","value":"npubFirst"}
        ]}
        """#.utf8)
        let feed = try JSONDecoder().decode(FeedResponse.self, from: data)
        XCTAssertEqual(feed.fundingLinks.map(\.url),
                       ["http://two.example", "https://three.example", "https://five.example"])
        XCTAssertEqual(feed.fundingLinks.map(\.label), ["Two", nil, "Five"])
        XCTAssertEqual(feed.websiteURL?.absoluteString, "https://site.example")
        XCTAssertEqual(feed.npub, "npubFirst")
    }

    func testFundingRejectsHostlessURLsAndLimitsAfterValidation() throws {
        let rows: [[String: Any]] = [
            ["position": 0, "link_type": "funding", "url": "https:/no-host"],
            ["position": 1, "link_type": "funding", "url": NSNull()],
            ["position": 2, "link_type": "funding", "url": "javascript:alert(1)"]
        ] + (3...6).map { ["position": $0, "link_type": "funding", "url": "https://example.com/\($0)", "label": ""] }
        let data = try JSONSerialization.data(withJSONObject: ["feed_guid": "f", "title": "Feed", "source_links": rows])
        let feed = try JSONDecoder().decode(FeedResponse.self, from: data)
        XCTAssertEqual(feed.fundingLinks.compactMap { URL(string: $0.url)?.path }, ["/3", "/4", "/5"])
        XCTAssertNil(feed.fundingLinks.first?.label)
        XCTAssertNil(feed.websiteURL)
        XCTAssertNil(feed.npub)
        let missing = try JSONDecoder().decode(FeedResponse.self, from: Data(#"{"feed_guid":"f","title":"Feed"}"#.utf8))
        XCTAssertTrue(missing.fundingLinks.isEmpty)
        XCTAssertNil(missing.sourceLinks)
        XCTAssertNil(missing.sourceIDs)
    }
}

extension MusicIndexAPITests {
    func testCuratorRoutesAndFields() throws {
        let base = URL(string: "https://example.com")!
        let routes: [(MusicIndexRoute, String, [String: String])] = [
            (.playlistPublishers, "/v1/feeds/playlist-publishers", ["limit": "200", "cursor": "next"]),
            (.recentFeeds(artistKey: nil, medium: "musicL", limit: 200), "/v1/feeds/recent",
             ["medium": "musicL", "limit": "200", "cursor": "next"])
        ]
        for (route, path, query) in routes {
            let url = route.url(base: base, cursor: "next")
            XCTAssertEqual(url.path, path)
            XCTAssertEqual(Dictionary(uniqueKeysWithValues: URLComponents(url: url, resolvingAgainstBaseURL: false)!
                .queryItems!.map { ($0.name, $0.value!) }), query)
        }
        let publisher = try JSONDecoder().decode(PlaylistPublisherRow.self, from: Data(#"""
        {"feed_guid":"c","title":"Curator","image_url":"https://example.com/art.jpg","agreed_roles":["artist"],
         "two_way_playlist_link_count":4,"newest_playlist_at":1764720000}
        """#.utf8))
        XCTAssertEqual(publisher.imageURL, "https://example.com/art.jpg")
        XCTAssertEqual(publisher.curatorItem, CuratorRouteItem(feedGuid: "c", title: "Curator", agreedRoles: ["artist"],
                                                            twoWayPlaylistLinkCount: 4, newestPlaylistAt: 1764720000))
        let playlist = try JSONDecoder().decode(FeedSummaryRow.self, from: Data(#"""
        {"feed_guid":"p","title":"Playlist",
         "confirmed_publisher":{"feed_guid":"c","title":"Curator","role":"curator","role_agreement":"both"},
         "unconfirmed_publisher":{"feed_guid":"u","title":"Unconfirmed"}}
        """#.utf8))
        XCTAssertEqual(playlist.confirmedPublisher?.title, "Curator")
        XCTAssertEqual(playlist.confirmedPublisher?.curatorLink,
                       CuratorPlaylistLink(feedGuid: "c", role: "curator", roleAgreement: "both"))
        XCTAssertEqual(playlist.unconfirmedPublisher?.feedGuid, "u")
        XCTAssertEqual(playlist.unconfirmedPublisher?.title, "Unconfirmed")
        XCTAssertNil(playlist.unconfirmedPublisher?.role)
        let old = try JSONDecoder().decode(FeedSummaryRow.self, from: Data(#"{"feed_guid":"p","title":"Playlist"}"#.utf8))
        XCTAssertNil(old.confirmedPublisher)
        XCTAssertNil(old.unconfirmedPublisher)
    }

    func testPlaylistLinksCapabilityRequiresExactName() throws {
        for (names, expected) in [(["playlist_links"], true), ([], false),
                                  (["playlist_link", "PLAYLIST_LINKS", "search_medium"], false)] {
            let data = try JSONSerialization.data(withJSONObject: ["capabilities": names])
            XCTAssertEqual(try JSONDecoder().decode(NodeCapabilities.self, from: data).playlistLinks, expected)
        }
    }
}

extension MusicIndexAPITests {
    func testPublisherLinkMapsEveryFieldAndRejectsReverseDirection() throws {
        let json = #"{"publisher_feed_guid":"p","remote_feed_title":"Publisher","direction":"music_to_publisher","music_feed_guid":"m","remote_release_artist":"Artist","remote_release_artist_source":"itunes_author","two_way_validated":true,"role_agreement":"both","publisher_rel":"artist","music_rel":"artist","music_names_publisher":false}"#
        let row = try JSONDecoder().decode(PublisherRow.self, from: Data(json.utf8))
        XCTAssertEqual(row.releaseLink, ReleasePublisherLink(
            feedGuid: "p", remoteFeedTitle: "Publisher", remoteReleaseArtist: "Artist",
            remoteReleaseArtistSource: "itunes_author", twoWayValidated: true,
            roleAgreement: "both", publisherRel: "artist", musicRel: "artist"
        ))
        let reverse = json.replacingOccurrences(of: "music_to_publisher", with: "publisher_to_music")
        XCTAssertNil(try JSONDecoder().decode(PublisherRow.self, from: Data(reverse.utf8)).releaseLink)
    }

    func testArtistFactsRouteAndEveryBindingField() throws {
        let url = MusicIndexRoute.artistFacts.url(base: MusicIndexClient.defaultBase, cursor: nil)
        XCTAssertEqual(url.path, "/v1/feeds/recent")
        XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems, [
            URLQueryItem(name: "medium", value: "publisher"), URLQueryItem(name: "include", value: "link_facts"),
            URLQueryItem(name: "limit", value: "200")
        ])
        let json = #"{"feed_guid":"p","title":"Publisher","release_artist":"Artist","release_artist_source":"itunes_author","two_way_link_count":3,"two_way_playlist_link_count":2,"agreed_roles":["artist"],"confirmed_release_artists":["Artist"],"first_named_count":1}"#
        let row = try JSONDecoder().decode(PublisherFactsRow.self, from: Data(json.utf8))
        XCTAssertEqual(row.facts, PublisherFacts(
            title: "Publisher", releaseArtist: "Artist", releaseArtistSource: "itunes_author",
            twoWayLinkCount: 3, twoWayPlaylistLinkCount: 2, agreedRoles: ["artist"],
            confirmedReleaseArtists: ["Artist"], firstNamedCount: 1
        ))
    }

    func testLinkFactsRequiresTheFeedListIncludeCapability() throws {
        for (json, expected) in [
            (#"{"capabilities":[]}"#, false),
            (#"{"capabilities":["link_facts"]}"#, false),
            (#"{"capabilities":[],"include_params":{"artist_list":["link_facts"]}}"#, false),
            (#"{"capabilities":[],"include_params":{"feed_list":["named_feeds"]}}"#, false),
            (#"{"capabilities":[],"include_params":{"feed_list":["link_facts"]}}"#, true)
        ] {
            XCTAssertEqual(try JSONDecoder().decode(NodeCapabilities.self, from: Data(json.utf8)).linkFacts, expected)
        }
    }
}
