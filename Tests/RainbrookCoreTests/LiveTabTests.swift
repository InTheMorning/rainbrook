import Foundation
import XCTest
@testable import RainbrookCore

final class LiveTabTests: XCTestCase {
    private func fixture(_ name: String) throws -> [[String: Any]] {
        let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors/musicindex")!
        let data = try Data(contentsOf: url)
        return try XCTUnwrap((JSONSerialization.jsonObject(with: data) as? [String: Any])?["data"] as? [[String: Any]])
    }

    private func page(_ rows: [[String: Any]]) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["data": rows, "pagination": ["cursor": NSNull(), "has_more": false]])
    }

    private func live(_ changes: [String: Any]) throws -> Data {
        var rows = try fixture("live-items")
        var row = rows[0]
        for (key, value) in changes { row[key] = value }
        rows[0] = row
        return try page(rows)
    }

    private func recent(_ changes: [String: Any]) throws -> Data {
        var rows = try fixture("recent-feeds")
        for index in rows.indices {
            for (key, value) in changes { rows[index][key] = value }
        }
        return try page(rows)
    }

    private func answer(_ body: Data, status: Int = 200) -> FakeMusicIndexHTTP.Answer {
        .init(status: status, retryAfter: nil, body: body)
    }

    private func refresh(_ tab: inout LiveTab, answers: [FakeMusicIndexHTTP.Answer], feeds: Set<String> = ["feed-guid"], keys: [String] = []) async {
        await tab.refresh(feeds: feeds, artistKeys: keys, client: MusicIndexClient(http: FakeMusicIndexHTTP(answers)), now: 10, unixNow: 2_000_000_000)
    }

    func testMatchingUsesBothTitlesWithoutFeedFilterAndKeepsSectionOrder() async throws {
        let base = try fixture("live-items")[0]
        func row(_ id: String, title: String, feedTitle: Any) -> [String: Any] {
            var row = base
            row["live_item_guid"] = id
            row["feed_guid"] = "unfollowed-" + id
            row["title"] = title
            row["feed_title"] = feedTitle
            return row
        }
        let http = FakeMusicIndexHTTP([
            answer(try page([
                row("title", title: "A CAFÉ concert", feedTitle: NSNull()),
                row("feed", title: "Concert", feedTitle: "Café Radio"),
                row("drop", title: "Other", feedTitle: "Other station")
            ])),
            answer(try page([row("soon", title: "Cafe tomorrow", feedTitle: "Station")]))
        ])
        let rows = try await LiveTab.matching("  cafe \n", client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(rows.map(\.id), ["title", "feed", "soon"])
        XCTAssertEqual(rows.map(\.section), [.liveNow, .liveNow, .startingSoon])
        XCTAssertEqual(rows.map(\.showsLiveDot), [true, true, false])
        let calls = await http.callCount()
        XCTAssertEqual(calls, 2)
    }

    func testMatchingEmptyTextDoesNotRead() async throws {
        let http = FakeMusicIndexHTTP([])
        let rows = try await LiveTab.matching(" \n ", client: MusicIndexClient(http: http), now: 0)
        XCTAssertTrue(rows.isEmpty)
        let calls = await http.callCount()
        XCTAssertEqual(calls, 0)
    }

    func testUnfollowedRowsAreExcludedFromAllLiveViews() async throws {
        var tab = LiveTab()
        await refresh(&tab, answers: [answer(try live([:])), answer(try live([:])), answer(try live([:]))], feeds: ["other"])
        XCTAssertTrue(tab.liveNow.isEmpty)
        XCTAssertTrue(tab.startingSoon.isEmpty)
        XCTAssertTrue(tab.recentlyLive.isEmpty)
    }

    func testRecentEndBoundaryAndStartFallback() async throws {
        let end = 1_000_000
        var tab = LiveTab()
        await tab.refresh(feeds: ["feed-guid"], artistKeys: [], client: MusicIndexClient(http: FakeMusicIndexHTTP([
            answer(try live([:])), answer(try live([:])), answer(try live(["scheduled_end": end]))
        ])), now: 10, unixNow: end + 604799)
        XCTAssertEqual(tab.recentlyLive.count, 1)
        await tab.refresh(feeds: ["feed-guid"], artistKeys: [], client: MusicIndexClient(http: FakeMusicIndexHTTP([
            answer(try live([:])), answer(try live([:])), answer(try live(["scheduled_end": end]))
        ])), now: 20, unixNow: end + 604800)
        XCTAssertTrue(tab.recentlyLive.isEmpty)
        await tab.refresh(feeds: ["feed-guid"], artistKeys: [], client: MusicIndexClient(http: FakeMusicIndexHTTP([
            answer(try live([:])), answer(try live([:])), answer(try live(["scheduled_end": NSNull(), "scheduled_start": end]))
        ])), now: 30, unixNow: end + 604799)
        XCTAssertEqual(tab.recentlyLive.count, 1)
    }

    func testLiveDotAndPlayState() async throws {
        var tab = LiveTab()
        await refresh(&tab, answers: [answer(try live([:])), answer(try live(["status": "pending", "enclosure_url": NSNull()])), answer(try live(["status": "ended", "scheduled_end": 1_999_999_999]))])
        XCTAssertTrue(tab.liveNow[0].showsLiveDot)
        XCTAssertFalse(tab.startingSoon[0].showsLiveDot)
        XCTAssertFalse(tab.recentlyLive[0].showsLiveDot)
        XCTAssertFalse(tab.startingSoon[0].canPlay)
        await refresh(&tab, answers: [answer(try live([:])), answer(try live([:])), answer(try live([:]))])
        XCTAssertTrue(tab.liveNow[0].canPlay)
    }

    func testSectionsSortAndKeepRowsOnFailure() async throws {
        var tab = LiveTab()
        let upcoming = try live(["scheduled_start": 10])
        await refresh(&tab, answers: [answer(try live([:])), answer(upcoming), answer(try live(["scheduled_end": 1_999_999_999]))])
        let oldSoon = tab.startingSoon
        let oldNow = tab.liveNow
        let oldRecent = tab.recentlyLive
        await tab.refresh(feeds: ["feed-guid"], artistKeys: [], client: MusicIndexClient(http: FakeMusicIndexHTTP([
            answer(try live([:])), answer(Data(), status: 500), answer(try live(["scheduled_end": 1_999_999_999]))
        ])), now: 20, unixNow: 2_000_000_000)
        XCTAssertEqual(tab.startingSoon, oldSoon)
        XCTAssertEqual(tab.liveNow, oldNow)
        XCTAssertEqual(tab.recentlyLive, oldRecent)
        XCTAssertTrue(tab.isUnavailable)
        await refresh(&tab, answers: [answer(try live([:])), answer(upcoming), answer(try live(["scheduled_end": 1_999_999_999]))])
        XCTAssertFalse(tab.isUnavailable)
    }

    func testRefreshIntervalAndEmptyRequests() async {
        var tab = LiveTab()
        XCTAssertTrue(tab.isDue(now: 0))
        await refresh(&tab, answers: [], feeds: [], keys: [])
        XCTAssertFalse(tab.isDue(now: 69))
        XCTAssertTrue(tab.isDue(now: 70))
        XCTAssertTrue(LiveTab.needsFollow(FollowList()))
        let http = FakeMusicIndexHTTP([])
        await tab.refresh(feeds: [], artistKeys: [], client: MusicIndexClient(http: http), now: 80, unixNow: 0)
        let calls = await http.callCount()
        XCTAssertEqual(calls, 0)
    }

    func testRecentFeedsMergeSortAndLimit() async throws {
        let base = try fixture("recent-feeds")[0]
        let rows = (0..<25).map { index -> [String: Any] in
            var row = base
            row["feed_guid"] = "release-\(index)"
            row["release_date"] = index
            row["title"] = "Release \(index)"
            return row
        }
        let one = try page(Array(rows.prefix(13)))
        let two = try page(Array(rows.suffix(13)) + [rows[0]])
        var tab = LiveTab()
        await tab.refresh(feeds: [], artistKeys: ["a", "b"], client: MusicIndexClient(http: FakeMusicIndexHTTP([answer(one), answer(two)])), now: 1, unixNow: 0)
        XCTAssertEqual(tab.newReleases.count, 20)
        XCTAssertEqual(tab.newReleases.first?.id, "release-24")
        XCTAssertEqual(Set(tab.newReleases.map(\.id)).count, 20)
    }

    /// ADR 0037 §The data source item 6: a failed read of one artist keeps the earlier releases.
    func testRecentFeedsFailureKeepsEarlierReleases() async throws {
        var tab = LiveTab()
        await refresh(&tab, answers: [answer(try recent([:])), answer(try recent([:]))], feeds: [], keys: ["a", "b"])
        let earlier = tab.newReleases
        XCTAssertFalse(earlier.isEmpty)
        await refresh(&tab, answers: [answer(try page([])), answer(Data(), status: 500)], feeds: [], keys: ["a", "b"])
        XCTAssertEqual(tab.newReleases, earlier)
        XCTAssertTrue(tab.isUnavailable)
    }
}
