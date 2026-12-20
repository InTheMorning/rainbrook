// Fixtures copied from stophammer docs/API.md at commit cf56387.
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
        do {
            _ = try await client.feed(guid: "private:feed", group: .music, now: 0)
            XCTFail("A private key must not reach HTTP")
        } catch { XCTAssertEqual(error as? MusicIndexError, .privateItem) }
        // The lib gives no track value URL for a local key (ADR 0045 item 7).
        let privateFeed = await client.trackValue(feedGuid: "private:feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        let privateTrack = await client.trackValue(feedGuid: "feed", trackGuid: "private:track", group: .music, playID: "p", now: 0)
        XCTAssertNil(privateFeed)
        XCTAssertNil(privateTrack)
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
    }

    func test429StopsEveryReadUntilRetryTime() async throws {
        let http = FakeMusicIndexHTTP([
            response(status: 429, retryAfter: "12"),
            response(status: 200, body: #"{"data":{"feed_guid":"f","title":"Feed"}}"#)
        ])
        let client = MusicIndexClient(http: http)
        do {
            _ = try await client.feed(guid: "f", group: .music, now: 100)
            XCTFail("Expected 429 stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 112)) }
        do {
            _ = try await client.feed(guid: "f", group: .music, now: 111)
            XCTFail("Expected active stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 112)) }
        let callsDuringStop = await http.callCount()
        XCTAssertEqual(callsDuringStop, 1)

        let feed = try await client.feed(guid: "f", group: .music, now: 112)
        XCTAssertEqual(feed.feedGuid, "f")
        let callsAtLimit = await http.callCount()
        XCTAssertEqual(callsAtLimit, 2)

        let fallback = FakeMusicIndexHTTP([response(status: 429, retryAfter: nil)])
        let fallbackClient = MusicIndexClient(http: fallback)
        do {
            _ = try await fallbackClient.feed(guid: "f", group: .music, now: 50)
            XCTFail("Expected fallback stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 80)) }
    }

    func testStatusAndDecodeErrors() async throws {
        let statusClient = MusicIndexClient(http: FakeMusicIndexHTTP([response(status: 500)]))
        do {
            _ = try await statusClient.feed(guid: "f", group: .music, now: 0)
            XCTFail("Expected status error")
        } catch { XCTAssertEqual(error as? MusicIndexError, .status(500)) }

        let decodeClient = MusicIndexClient(http: FakeMusicIndexHTTP([response(status: 200, body: "not json")]))
        do {
            _ = try await decodeClient.feed(guid: "f", group: .music, now: 0)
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
    // ADR 0047 §The value of an on-demand item item 5. The lib cases of track-value-cases.json check the URL and the
    // decode. This test checks the HTTP call of the app with the live fixture.
    func testTrackValueReadsTheLibURLAndDecodesTheFixture() async throws {
        let body = try fixture("track-payment-routes")
        let http = FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: body)])
        let client = MusicIndexClient(http: http)

        let value = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "play-1", now: 0)

        let requested = await http.requestedURLs()
        XCTAssertEqual(requested.map(\.absoluteString),
                       ["https://api.musicindex.org/v1/feeds/feed/tracks/track?include=payment_routes"])
        let read = try XCTUnwrap(value)
        XCTAssertEqual(read, boostReadTrackValue(bytes: body, playId: "play-1"))
        XCTAssertTrue(read.hasValue)
        XCTAssertEqual(read.play.playId, "play-1")
        XCTAssertEqual(read.play.destinations.count, 1)
    }

    func testTrackValueGivesNilForAnErrorStatusAndStopsAfter429() async {
        let client = MusicIndexClient(http: FakeMusicIndexHTTP([
            .init(status: 500, retryAfter: nil, body: Data()),
            .init(status: 429, retryAfter: "12", body: Data())
        ]))
        let failed = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        XCTAssertNil(failed)
        let stopped = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        XCTAssertNil(stopped)
        do {
            _ = try await client.feed(guid: "f", group: .music, now: 1)
            XCTFail("The 429 answer stops each read")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 12)) }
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

extension MusicIndexAPITests {
    /// The crate reads the feed body of a play value (musicindex ADR 0117 R-CORE-1). The app keeps the status 200
    /// check, and gives the payload only when the crate gives a result.
    func testThePlayValueFeedReadGivesThePayloadOnlyFor200WithData() async throws {
        let feedBody = try fixture("feed")
        let valueBody = try fixture("track-payment-routes")
        let value = boostReadTrackValue(bytes: valueBody, playId: "p")
        XCTAssertNotNil(value?.payload)

        let client = MusicIndexClient(http: FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: feedBody)]))
        let feed = await client.trackValueFeed(guid: "f", group: .music, now: 0)
        XCTAssertEqual(feed?.title, "Feed Title")
        XCTAssertEqual(BoostTrackValueFeed.playPayload(feed: feed, value: value), value?.payload)

        let noData = Data(#"{"meta":{"api_version":"v1"}}"#.utf8)
        let empty = MusicIndexClient(http: FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: noData)]))
        let emptyFeed = await empty.trackValueFeed(guid: "f", group: .music, now: 0)
        XCTAssertNil(emptyFeed)
        XCTAssertNil(BoostTrackValueFeed.playPayload(feed: emptyFeed, value: value))

        let missing = MusicIndexClient(http: FakeMusicIndexHTTP([.init(status: 404, retryAfter: nil, body: feedBody)]))
        let missingFeed = await missing.trackValueFeed(guid: "f", group: .music, now: 0)
        XCTAssertNil(missingFeed)
        XCTAssertNil(BoostTrackValueFeed.playPayload(feed: missingFeed, value: value))
    }
}
