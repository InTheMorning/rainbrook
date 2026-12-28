import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0140 R-LIVEROW-1.
final class FeedLiveRowTests: XCTestCase {
    private func page(_ guid: String, group: MediumGroup) async throws -> FeedPageView {
        let runner = ListRunner(list: FeedPage(baseUrl: UITestLaunchData.indexBase), http: UITestIndexHTTP(liveReminders: true))
        return try await runner.resolved(kind: .release, feedGuid: guid, group: group, explicitItems: .showAll)
    }

    func testTheFixtureGivesEachStateOfTheLiveRow() async throws {
        let show = try await page(UITestIndexHTTP.showGuid, group: .podcast)
        XCTAssertEqual(show.liveRow?.state, .liveNow)
        XCTAssertEqual(show.liveRow?.title, "Homegrown Test Show 24 Hour Livestream")
        XCTAssertNotNil(show.liveRow?.stream)

        let release = try await page(UITestIndexHTTP.cedarFeedGuid, group: .music)
        XCTAssertEqual(release.liveRow?.state, .liveNow)
        XCTAssertTrue(release.hasLiveItem)

        let short = try await page(UITestIndexHTTP.shortShowGuid, group: .podcast)
        guard case .next? = short.liveRow?.state else { return XCTFail("The row does not show the next live item.") }
        XCTAssertNil(short.liveRow?.stream)

        let quiet = try await page(UITestIndexHTTP.quietShowGuid, group: .podcast)
        XCTAssertNil(quiet.liveRow)
        XCTAssertFalse(quiet.hasLiveItem)
    }

    /// The runner gives the current Unix time with the answer, so a start in the past gives no row.
    func testAStartInThePastGivesNoRow() async throws {
        for (now, hasRow) in [(Int64(999), true), (1_001, false)] {
            let feed = Data("""
            {"data":{"feed_guid":"f","title":"Show","feed_url":"https://example.org/rss","copy_count":0,"created_at":0,
            "updated_at":0,"explicit":false,"tracks":[],"live_items":[{"live_item_guid":"l","title":"Live","status":"pending",
            "scheduled_start":1000,"confirming_relay":false,"explicit":false,"link_scheme_added":false,"in_now_view":false,
            "in_upcoming_view":true,"alternate_enclosures":[],"live_values":[]}]},
            "pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}
            """.utf8)
            let runner = ListRunner(list: FeedPage(baseUrl: "https://example.org"),
                                    http: FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: feed)]),
                                    unixClock: { now })
            let view = try await runner.resolved(kind: .release, feedGuid: "f", group: .podcast, explicitItems: .showAll)
            XCTAssertTrue(view.hasLiveItem)
            XCTAssertEqual(view.liveRow != nil, hasRow)
        }
    }

    func testTheRowPlaysWhenItsLiveItemOrItsSourcePlays() async throws {
        let guid = UITestIndexHTTP.showGuid
        let view = try await page(guid, group: .podcast)
        let row = try XCTUnwrap(view.liveRow)
        let item = try XCTUnwrap(row.playItem(feedGuid: guid, group: .podcast, feedTitle: "Show", imageUrl: nil,
                                              isExplicit: false))
        XCTAssertTrue(item.canPlay)
        XCTAssertEqual(item.id, row.liveItemGuid)
        XCTAssertEqual(item.streamURL?.absoluteString, "https://live.invalid/stream")
        XCTAssertTrue(PlayingStream(liveItem: item, station: nil, control: .stop).plays(row, feedGuid: guid))

        func station(_ candidates: [MediaCandidate]) -> PlayingStream {
            PlayingStream(liveItem: nil, station: StationPlay(id: "s", candidates: candidates, versions: [], liveValues: [],
                                                              trackInfo: nil, selectedBandwidth: nil), control: .stop)
        }
        XCTAssertTrue(station(item.candidates).plays(row, feedGuid: guid))
        XCTAssertFalse(station([]).plays(row, feedGuid: guid))

        // The same live item GUID in a different feed is a different live item.
        var other = item
        other.feedGuid = "other"
        other.candidates = []
        XCTAssertFalse(PlayingStream(liveItem: other, station: nil, control: .stop).plays(row, feedGuid: guid))
        // An address change of the feed does not end **Playing** of the same live item.
        other.feedGuid = guid
        XCTAssertTrue(PlayingStream(liveItem: other, station: nil, control: .stop).plays(row, feedGuid: guid))
    }

    func testARowWithNoStreamHasNoPlayItem() {
        let row = FeedLiveRow(state: .liveNow, liveItemGuid: "l", title: "Live", stream: nil)
        XCTAssertNil(row.playItem(feedGuid: "f", group: .music, feedTitle: "F", imageUrl: nil, isExplicit: false))
    }

    /// musicindex ADR 0125 R-VIEW-3 item 3.
    func testThePageSendsNoRequestWhileTheAppIsNotActive() async throws {
        let http = FakeMusicIndexHTTP([.init(status: 404, retryAfter: nil, body: Data())])
        let runner = ListRunner(list: FeedPage(baseUrl: "https://example.org"), http: http)
        await runner.sendState(of: SceneActivity(isActive: false))
        await runner.openPage(kind: .release, feedGuid: "f", group: .podcast, explicitItems: .showAll, client: nil)
        try await Task.sleep(for: .milliseconds(50))
        let paused = await http.requestedURLs()
        XCTAssertEqual(paused, [])
        await runner.sendState(of: SceneActivity(isActive: true))
        try await Task.sleep(for: .milliseconds(50))
        let resumed = await http.requestedURLs()
        XCTAssertEqual(resumed.count, 1)
    }
}
