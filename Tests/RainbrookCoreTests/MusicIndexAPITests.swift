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
        let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
        do {
            _ = try await client.playFeed(guid: "private:feed", group: .music, now: 0)
            XCTFail("A private key must not reach HTTP")
        } catch { XCTAssertEqual(error as? MusicIndexError, .privateItem) }
        // The lib gives no track value URL for a local key (ADR 0045 item 7).
        let privateFeed = await client.trackValue(feedGuid: "private:feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        let privateTrack = await client.trackValue(feedGuid: "feed", trackGuid: "private:track", group: .music, playID: "p", now: 0)
        XCTAssertNil(privateFeed.value)
        XCTAssertNil(privateFeed.media)
        XCTAssertNil(privateTrack.value)
        XCTAssertNil(privateTrack.media)
        let calls = await http.callCount()
        XCTAssertEqual(calls, 0)
    }

    func testDocumentedResponsesDecode() throws {
        let feed = try XCTUnwrap(readPlayFeed(body: fixture("feed")))
        XCTAssertEqual(feed.title, "Feed Title")
        XCTAssertEqual(feed.websiteUrl, "https://artist.example.com")
        XCTAssertEqual(feed.npub, "npub1...")
    }

    func test429StopsEveryReadUntilRetryTime() async throws {
        let http = FakeMusicIndexHTTP([
            response(status: 429, retryAfter: "12"),
            response(status: 200, body: #"{"data":{"feed_guid":"f","title":"Feed"}}"#)
        ])
        let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
        do {
            _ = try await client.playFeed(guid: "f", group: .music, now: 100)
            XCTFail("Expected 429 stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 112)) }
        do {
            _ = try await client.playFeed(guid: "f", group: .music, now: 111)
            XCTFail("Expected active stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 112)) }
        let callsDuringStop = await http.callCount()
        XCTAssertEqual(callsDuringStop, 1)

        let feed = try await client.playFeed(guid: "f", group: .music, now: 112)
        XCTAssertEqual(feed?.title, "Feed")
        let callsAtLimit = await http.callCount()
        XCTAssertEqual(callsAtLimit, 2)

        let fallback = FakeMusicIndexHTTP([response(status: 429, retryAfter: nil)])
        let fallbackClient = MusicIndexClient(http: fallback, scene: await SceneActivity(isActive: true))
        do {
            _ = try await fallbackClient.playFeed(guid: "f", group: .music, now: 50)
            XCTFail("Expected fallback stop")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 80)) }
    }

    func testStatusErrorThrowsAndABodyWithNoDataGivesNil() async throws {
        let statusClient = MusicIndexClient(http: FakeMusicIndexHTTP([response(status: 500)]), scene: await SceneActivity(isActive: true))
        do {
            _ = try await statusClient.playFeed(guid: "f", group: .music, now: 0)
            XCTFail("Expected status error")
        } catch { XCTAssertEqual(error as? MusicIndexError, .status(500)) }

        // The crate reads the body (musicindex ADR 0117 R-CORE-1). A body that is not JSON gives no feed.
        let decodeClient = MusicIndexClient(http: FakeMusicIndexHTTP([response(status: 200, body: "not json")]), scene: await SceneActivity(isActive: true))
        let feed = try await decodeClient.playFeed(guid: "f", group: .music, now: 0)
        XCTAssertNil(feed)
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
        if let optionsAnswer, url.absoluteString == nodeOptionsUrl(baseUrl: defaultNode()) {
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
        let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))

        let (value, media) = await client.trackValue(
            feedGuid: "feed", trackGuid: "track", group: .music, playID: "play-1", now: 0
        )

        let requested = await http.requestedURLs()
        XCTAssertEqual(requested.map(\.absoluteString),
                       ["\(defaultNode())/v1/feeds/feed/tracks/track?include=payment_routes%2Csource_enclosures"])
        let read = try XCTUnwrap(value)
        XCTAssertEqual(read, boostReadTrackValue(bytes: body, playId: "play-1"))
        XCTAssertNotNil(media?.candidates.firstSource)
        XCTAssertTrue(read.hasValue)
        XCTAssertEqual(read.play.playId, "play-1")
        XCTAssertEqual(read.play.destinations.count, 1)
    }

    func testTrackValueGivesNilForAnErrorStatusAndStopsAfter429() async {
        let client = MusicIndexClient(http: FakeMusicIndexHTTP([
            .init(status: 500, retryAfter: nil, body: Data()),
            .init(status: 429, retryAfter: "12", body: Data())
        ]), scene: await SceneActivity(isActive: true))
        let failed = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        XCTAssertNil(failed.value)
        XCTAssertNil(failed.media)
        let stopped = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        XCTAssertNil(stopped.value)
        XCTAssertNil(stopped.media)
        do {
            _ = try await client.playFeed(guid: "f", group: .music, now: 1)
            XCTFail("The 429 answer stops each read")
        } catch { XCTAssertEqual(error as? MusicIndexError, .stopped(untilSeconds: 12)) }
    }

    func testOneTrackReadDecodesValueAndMediaIndependently() async throws {
        let url = "https://media.example.org/instrumental.mp3"
        let source: [String: Any] = [
            "entity_id": "track", "entity_type": "track", "extraction_path": "alternate",
            "is_primary": false, "observed_at": 0, "position": 1, "source": "feed",
            "mime_type": "audio/mpeg", "rel": "instrumental", "url": url,
        ]
        let fixture = try XCTUnwrap(JSONSerialization.jsonObject(with: fixture("track-payment-routes")) as? [String: Any])
        var data = try XCTUnwrap(fixture["data"] as? [String: Any])
        data["source_enclosures"] = [source]
        let withValue = try JSONSerialization.data(withJSONObject: ["data": data])
        data.removeValue(forKey: "payment_routes")
        let withoutValue = try JSONSerialization.data(withJSONObject: ["data": data])
        data.removeValue(forKey: "title")
        let unreadableValue = try JSONSerialization.data(withJSONObject: ["data": data])
        data = try XCTUnwrap(fixture["data"] as? [String: Any])
        data["source_enclosures"] = "invalid"
        let unreadableMedia = try JSONSerialization.data(withJSONObject: ["data": data])

        let http = FakeMusicIndexHTTP([withValue, withoutValue, unreadableValue, unreadableMedia].map {
            .init(status: 200, retryAfter: nil, body: $0)
        })
        let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
        let both = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        XCTAssertEqual(both.value?.hasValue, true)
        XCTAssertEqual(both.media?.versions.firstSource, url)
        let noValue = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        XCTAssertEqual(noValue.value?.hasValue, false)
        XCTAssertEqual(noValue.media, both.media)
        let invalidValue = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        XCTAssertNil(invalidValue.value)
        XCTAssertEqual(invalidValue.media, both.media)
        let invalidMedia = await client.trackValue(feedGuid: "feed", trackGuid: "track", group: .music, playID: "p", now: 0)
        XCTAssertEqual(invalidMedia.value, both.value)
        XCTAssertNil(invalidMedia.media)
        let calls = await http.callCount()
        XCTAssertEqual(calls, 4)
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
            XCTAssertEqual(choice.base, URL(string: defaultNode())!,
                           "Operator choice 2026-12-09, test-tools task 001: reject \(value) and use the default node.")
            XCTAssertEqual(choice.rejected, value)
        }
    }

    func testNoBaseArgumentGivesDefaultBase() {
        XCTAssertEqual(MusicIndexClient.base(argument: nil, debugBuild: true),
                       .init(base: URL(string: defaultNode())!, rejected: nil))
    }

    func testReleaseBuildIgnoresBaseArgument() {
        XCTAssertEqual(MusicIndexClient.base(argument: "http://192.168.1.20:8008", debugBuild: false),
                       .init(base: URL(string: defaultNode())!, rejected: nil),
                       "Operator choice 2026-12-09, test-tools task 001: a release build uses the default node.")
    }
}

extension MusicIndexAPITests {
    /// The crate reads the feed body of a play (musicindex ADR 0117 R-CORE-1). The app keeps the status 200 check.
    /// BoostPlayValues keeps the payload of the play only when the feed read gave a result (api task 061 rule B).
    func testThePlayKeepsThePayloadOnlyFor200WithData() async throws {
        let feedBody = try fixture("feed")
        let valueBody = try fixture("track-payment-routes")
        let value = boostReadTrackValue(bytes: valueBody, playId: "p")
        XCTAssertNotNil(value?.payload)

        func kept(_ answer: FakeMusicIndexHTTP.Answer) async -> (feed: PlayFeed?, value: BoostPlayValue?) {
            let client = MusicIndexClient(http: FakeMusicIndexHTTP([answer]), scene: await SceneActivity(isActive: true))
            let feed = (try? await client.playFeed(guid: "f", group: .music, now: 0)) ?? nil
            let values = BoostPlayValues()
            XCTAssertTrue(values.start(playId: "p"))
            XCTAssertTrue(values.readFeed(playId: "p", feedGuid: "f", itemTitle: "Item", feed: feed, payload: value?.payload))
            return (feed, values.value(playId: "p"))
        }

        let found = await kept(.init(status: 200, retryAfter: nil, body: feedBody))
        XCTAssertEqual(found.feed?.title, "Feed Title")
        XCTAssertEqual(found.value?.payload, value?.payload)
        XCTAssertEqual(found.value?.releaseName, "Feed Title")

        let noData = Data(#"{"meta":{"api_version":"v1"}}"#.utf8)
        let empty = await kept(.init(status: 200, retryAfter: nil, body: noData))
        XCTAssertNil(empty.feed)
        XCTAssertNil(empty.value?.payload)
        XCTAssertEqual(empty.value?.releaseName, "Item")

        let missing = await kept(.init(status: 404, retryAfter: nil, body: feedBody))
        XCTAssertNil(missing.feed)
        XCTAssertNil(missing.value?.payload)
    }

    /// The info menu of a play takes the website, the npub and the feed URL from the feed read, and keeps the
    /// track title (musicindex ADR 0117 R-CORE-1). A 404 gives no feed rows.
    func testTheInfoMenuFeedRowsComeFromA200FeedRead() async throws {
        let feedBody = try fixture("feed")
        let client = MusicIndexClient(http: FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: feedBody)]), scene: await SceneActivity(isActive: true))
        let feed = try await client.playFeed(guid: "f", group: .music, now: 0)
        let state = infoMenuState(input: .player(song: nil, trackTitle: "Track", feedGuid: "f", feed: feed,
                                                 supportLinks: [], station: nil), language: "en")
        let group = try XCTUnwrap(state.groups.first)
        XCTAssertEqual(group.title, "Now playing: Track")
        let actions = group.entries.map(\.action)
        XCTAssertTrue(actions.contains(.openUrl(url: "https://artist.example.com")))
        XCTAssertTrue(actions.contains(.openUrl(url: "https://njump.me/npub1...")))
        XCTAssertTrue(group.entries.map(\.label).contains("Website: artist.example.com"))

        let missing = MusicIndexClient(http: FakeMusicIndexHTTP([.init(status: 404, retryAfter: nil, body: feedBody)]), scene: await SceneActivity(isActive: true))
        let missingFeed = try? await missing.playFeed(guid: "f", group: .music, now: 0)
        let none = infoMenuState(input: .player(song: nil, trackTitle: "Track", feedGuid: "f", feed: missingFeed ?? nil,
                                                supportLinks: [], station: nil), language: "en")
        XCTAssertEqual(none.groups.map(\.title), ["Now playing: Track"])
        XCTAssertEqual(none.groups.first?.entries.map(\.label), ["Listing on musicindex.org"])
    }
}
