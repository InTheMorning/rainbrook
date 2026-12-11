// Fixtures copied from stophammer docs/API.md at commit cf56387.
// track.json is the GET /v1/tracks/{guid} example (line 2239). The API.md text has "payment_routes": [...], which is
// not valid JSON. The fixture has an empty list there.
// The live_values fields follow the current node schema.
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
        let http = FakeMusicIndexHTTP(Array(repeating: response(status: 200, body: "{}"), count: 4))
        let client = MusicIndexClient(http: http)
        let routes: [MusicIndexRoute] = [
            .feed(guid: "private:feed"),
            .track(feedGuid: "private:feed", trackGuid: "track"),
            .trackValue(feedGuid: "feed", trackGuid: "private:track")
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

    func testDocumentedResponsesDecode() throws {
        let feed = try JSONDecoder().decode(MusicIndexObject<FeedResponse>.self, from: fixture("feed")).data
        XCTAssertEqual(feed.title, "Feed Title")
        XCTAssertEqual(feed.tracks?.first?.title, "Track")
        XCTAssertEqual(feed.sourceLinks?.count, 2)
        XCTAssertEqual(feed.fundingLinks, [.init(url: "https://artist.example.com/donate", label: "Support the artist", shownText: "Support the artist")])
        XCTAssertEqual(feed.websiteURL?.absoluteString, "https://artist.example.com")
        XCTAssertEqual(feed.npub, "npub1...")

        let track = try JSONDecoder().decode(MusicIndexObject<TrackResponse>.self, from: fixture("track")).data
        XCTAssertEqual(track.title, "Track Title")
        XCTAssertEqual(track.enclosureURL, "https://example.com/track.mp3")
    }

    func testRouteURLs() throws {
        let base = URL(string: "https://api.musicindex.org")!
        func query(_ route: MusicIndexRoute, cursor: String? = nil) -> (String, [String: String]) {
            let url = route.url(base: base, cursor: cursor)
            let values = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            return (url.path, Dictionary(uniqueKeysWithValues: values.map { ($0.name, $0.value!) }))
        }
        XCTAssertEqual(query(.feed(guid: "feed-id")).1["include"], "tracks,remote_items,publisher,source_links,source_ids")
        XCTAssertEqual(query(.track(feedGuid: "f", trackGuid: "t")).0, "/v1/feeds/f/tracks/t")
        XCTAssertEqual(query(.feed(guid: "f"), cursor: "next").1["cursor"], "next")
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
            let _: FeedResponse = try await client.object(.feed(guid: "f"), now: 111)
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

actor FakeMusicIndexHTTP: MusicIndexHTTP {
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.unsupportedURL)
    }

    struct Answer: Sendable { let status: Int; let retryAfter: String?; let body: Data }
    private var answers: [Answer]
    private let optionsAnswer: Answer?
    private var calls = 0
    private var urls: [URL] = []
    init(_ answers: [Answer], optionsAnswer: Answer? = nil) { self.answers = answers; self.optionsAnswer = optionsAnswer }
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        calls += 1
        urls.append(url)
        if let optionsAnswer, url.absoluteString == nodeOptionsUrl(baseUrl: MusicIndexClient.defaultBase.absoluteString) {
            return (optionsAnswer.status, optionsAnswer.retryAfter, optionsAnswer.body)
        }
        let answer = answers.removeFirst()
        return (answer.status, answer.retryAfter, answer.body)
    }
    func callCount() -> Int { calls }
    func requestedURLs() -> [URL] { urls }
}

extension MusicIndexAPITests {
    // ADR 0047 §The value of an on-demand item item 5.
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
    func testBaseArgumentAcceptsHTTPAndHTTPSInDebugBuild() {
        for value in ["http://192.168.1.20:8008", "https://test.example/api"] {
            let choice = MusicIndexClient.base(argument: value, debugBuild: true)
            XCTAssertEqual(choice.base, URL(string: value), "Operator choice 2026-12-09, test-tools task 001.")
            XCTAssertNil(choice.rejected)
        }
    }

    func testBaseArgumentRejectsOtherValues() {
        for value in ["", "api.musicindex.org", "ftp://host/x", "file:///tmp/x", "http://", "/relative/path"] {
            let choice = MusicIndexClient.base(argument: value, debugBuild: true)
            XCTAssertEqual(choice.base, MusicIndexClient.defaultBase,
                           "Operator choice 2026-12-09, test-tools task 001: reject \(value) and use defaultBase.")
            XCTAssertEqual(choice.rejected, value)
        }
    }

    func testNoBaseArgumentGivesDefaultBase() {
        XCTAssertEqual(MusicIndexClient.base(argument: nil, debugBuild: true),
                       .init(base: MusicIndexClient.defaultBase, rejected: nil))
    }

    func testReleaseBuildIgnoresBaseArgument() {
        XCTAssertEqual(MusicIndexClient.base(argument: "http://192.168.1.20:8008", debugBuild: false),
                       .init(base: MusicIndexClient.defaultBase, rejected: nil),
                       "Operator choice 2026-12-09, test-tools task 001: a release build uses defaultBase.")
    }
}
