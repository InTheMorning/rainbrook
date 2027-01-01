import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class SearchListRunnerTests: XCTestCase {
    private let options = SearchListOptions(plan: SearchPlanOptions(
        sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true
    ), playlistLinks: true, podcasts: false)
    private let base = URL(string: "https://search.example")!

    private func fixture() throws -> Data {
        let url = Bundle.module.url(forResource: "search", withExtension: "json", subdirectory: "Vectors/musicindex")!
        return try Data(contentsOf: url)
    }

    private func runner(_ http: ControlledSearchHTTP, clock: SearchClock = SearchClock()) -> SearchListRunner {
        SearchListRunner(http: http, base: base, options: options, clock: { clock.read() }, sleep: { _ in
            throw CancellationError()
        })
    }

    private func view(
        _ runner: SearchListRunner, matching predicate: @escaping @Sendable (SearchListView) -> Bool
    ) async throws -> SearchListView {
        try await withThrowingTaskGroup(of: SearchListView.self) { group in
            group.addTask {
                for await view in await runner.views { if predicate(view) { return view } }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(for: .seconds(3))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }

    func testOpenRunsPlanRequestsAndPublishesResponseRows() async throws { try await checkSearch(.open) }
    func testClosedCancelsRequestsAndRejectsLateResponse() async throws { try await checkSearch(.closed) }
    func testPausedOpenWaitsForResume() async throws { try await checkSearch(.paused) }
    func testWakeAtSleepsUntilTimeAndSendsClock() async throws { try await checkSearch(.wake) }

    @MainActor
    func testBrowseReleasesUseSavedSortForTheFirstRequestAndLayoutUsesTheSameRows() async throws {
        let defaults = UserDefaults(suiteName: "browse-lists-\(UUID())")!
        let preferences = PhoneListPreferences(defaults: defaults)
        preferences.selectSort(.aToZ, for: .browseReleases)
        let restarted = PhoneListPreferences(defaults: defaults)
        let http = ControlledSearchHTTP()
        let filter = SavedCatalogFilter(defaults: defaults)
        let client = MusicIndexClient(http: http, base: base, savedFilter: filter, scene: SceneActivity(isActive: true))
        let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)

        let opening = Task {
            await runner.bindNodeOptions(client)
            await runner.bindFilter(filter)
            await runner.bindSelections(restarted)
            await runner.openReleases(.all)
        }
        await http.waitForCalls(1)
        await http.answerAll(body: Data(#"{"capabilities":["sort"]}"#.utf8))
        await opening.value
        await http.waitForCalls(2)
        let first = await http.urls()
        XCTAssertEqual(first.map(\.path), ["/v1/node/capabilities", "/v1/feeds/by-name"])
        await http.answerAll(body: recentPage(["a", "b"], next: nil))
        let before = try await Self.listView(runner) { $0.rows.count == 2 && $0.state == .idle }
        let sortEntries = before.menu?.groups.first?.entries
        XCTAssertEqual(sortEntries?.first(where: \.checked)?.choice, .sort(sort: .aToZ))
        XCTAssertEqual(before.layout, .tiles)

        restarted.selectLayout(.rows, for: .browseReleases)
        let after = try await Self.listView(runner) { $0.layout == .rows }
        XCTAssertEqual(after.rows, before.rows)
        let afterLayout = await http.urls()
        XCTAssertEqual(afterLayout, first)

        await client.reloadNodeOptions()
        await http.waitForCalls(3)
        await http.answerAll(body: Data(#"{"capabilities":[]}"#.utf8))
        await http.waitForCalls(4)
        let changed = await http.urls()
        XCTAssertEqual(changed.map(\.path), first.map(\.path) + ["/v1/node/capabilities", "/v1/feeds/recent"])
        await http.answerAll(body: recentPage(["b", "a"], next: nil))
        let changedView = try await Self.listView(runner) { $0.rows.first?.id == "b" }
        XCTAssertEqual(changedView.rows.map(\.id), ["b", "a"])
        XCTAssertEqual(restarted.selections.sort(list: .browseReleases), .aToZ)
        await runner.stop()
    }

    @MainActor
    func testOpenShowPagesShareTheEpisodeSortAndKeepTheSourceQueue() async throws {
        let preferences = PhoneListPreferences(defaults: UserDefaults(suiteName: "show-lists-\(UUID())")!)
        preferences.selectSort(.oldest, for: .episodes)
        let saved = ValueUpdates(SavedItems(feedGuids: [], tracks: [:]))
        let scene = SceneActivity(isActive: true)
        let http = ControlledSearchHTTP()
        let first = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        let second = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        let readFirst = Task {
            await first.follow(kind: .release, feedGuid: "show", group: .podcast, showExplicit: true,
                               savedItems: saved, client: nil, scene: scene, preferences: preferences) { _ in }
        }
        let readSecond = Task {
            await second.follow(kind: .release, feedGuid: "show", group: .podcast, showExplicit: true,
                                savedItems: saved, client: nil, scene: scene, preferences: preferences) { _ in }
        }
        defer {
            readFirst.cancel()
            readSecond.cancel()
        }
        await http.waitForCalls(2)
        await http.answerAll(body: Data("""
            {"data":{"feed_guid":"show","title":"Show","feed_url":"https://feed.example/rss",
            "copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"raw_medium":"podcast",
            "tracks":[{"track_guid":"new","title":"New","pub_date":2},{"track_guid":"old","title":"Old","pub_date":1}]},
            "pagination":{"has_more":false},"meta":{"api_version":"1","node_pubkey":"test"}}
            """.utf8))
        await http.waitForCalls(4)
        await http.answerAll(body: Self.showTrack(guid: "new", date: 2))
        await http.waitForCalls(6)
        await http.answerAll(body: Self.showTrack(guid: "old", date: 1))

        // The stream has one subscriber. Use the current view while the page tasks run.
        for _ in 0..<300 {
            if await first.view.completeTracks, await second.view.completeTracks { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        for runner in [first, second] {
            let view = await runner.view
            XCTAssertEqual(view.episodes?.orderedRows(in: view.rows).map(\.trackGuid), ["old", "new"])
            XCTAssertEqual(view.items.map(\.trackGuid), ["new", "old"])
            XCTAssertEqual(view.queue(startingAt: 1)?.start, 1)
        }

        preferences.selectSort(.newest, for: .episodes)
        for _ in 0..<300 {
            if await first.view.episodes?.order == [0, 1], await second.view.episodes?.order == [0, 1] { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        for runner in [first, second] {
            let view = await runner.view
            XCTAssertEqual(view.episodes?.orderedRows(in: view.rows).map(\.trackGuid), ["new", "old"])
            XCTAssertEqual(view.items.map(\.trackGuid), ["new", "old"])
            XCTAssertEqual(view.queue(startingAt: 1)?.start, 1)
        }
        let requests = await http.urls()
        XCTAssertEqual(requests.count, 6)
    }

    private static func showTrack(guid: String, date: Int) -> Data {
        Data("""
            {"data":{"feed_guid":"show","track_guid":"\(guid)","title":"\(guid)","feed_title":"Show",
            "created_at":0,"updated_at":0,"explicit":false,"duration_secs":600,
            "enclosure_url":"https://audio.example/\(guid).mp3","pub_date":\(date)},
            "pagination":{"has_more":false},"meta":{"api_version":"1","node_pubkey":"test"}}
            """.utf8)
    }

    func testRecentFeedsOpen() async throws { try await checkRecent(.open) }
    func testRecentFeedsClosed() async throws { try await checkRecent(.closed) }
    func testRecentFeedsPaused() async throws { try await checkRecent(.paused) }
    func testRecentFeedsWake() async throws { try await checkRecent(.wake) }
    func testArtistNamesOpen() async throws { try await checkNames(.open) }
    func testArtistNamesClosed() async throws { try await checkNames(.closed) }
    func testArtistNamesPaused() async throws { try await checkNames(.paused) }
    func testArtistNamesWake() async throws { try await checkNames(.wake) }
    func testLiveTabOpen() async throws { try await checkLive(.open) }
    func testLiveTabClosed() async throws { try await checkLive(.closed) }
    func testLiveTabPaused() async throws { try await checkLive(.paused) }
    func testLiveTabWake() async throws { try await checkLive(.wake) }
    func testLiveTabMyStationsOpen() async throws { try await checkMyStations(.open) }

    func testTrackInformationUsesTheRunnerPauseAndRetriesAFailedRead() async throws {
        let http = ControlledSearchHTTP()
        let clock = SearchClock(100)
        let timer = SearchSleep()
        let runner = ListRunner(list: TrackInformation(baseUrl: base.absoluteString), http: http,
                                clock: { clock.read() }, sleep: { try await timer.sleep($0) })
        let subject = try XCTUnwrap(TrackInformationSubject(feedGuid: "f", trackGuid: "t", group: .podcast))
        await runner.send(subject.open)
        await http.waitForCalls(1)
        await http.failAll()
        let failure = try await Self.listView(runner) { if case .failed = $0.state { true } else { false } }
        XCTAssertNotNil(failure.retryText)

        await runner.send(subject.open)
        await http.waitForCalls(3)
        await http.answerFirst(status: 429, retryAfter: "2", body: Data())
        let paused = try await Self.listView(runner) { $0.state == .paused(untilMs: 2_100) }
        XCTAssertNil(paused.sheet)
        let duration = await timer.waitForSleep()
        XCTAssertEqual(duration, .seconds(2))
        clock.set(2_100)
        await timer.wake()
        await http.waitForCalls(4)

        let urls = await http.urls()
        XCTAssertEqual(urls.count, 4)
        XCTAssertEqual(Set(urls).count, 1)
        XCTAssertEqual(urls.first?.path, "/podcast/v1/feeds/f/tracks/t")
        let query = urls.first.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems }
        XCTAssertEqual(query?.first { $0.name == "include" }?.value,
                       "source_links,source_contributors,value_blocks,value_time_splits,local_value_time_splits")
        await http.answerAll(body: Self.informationTrack)
        let view = try await Self.listView(runner) { $0.state == .idle }
        XCTAssertEqual(view.sheet?.subjectTitle, "Episode")
        XCTAssertEqual(view.sheet?.links?.rows.first?.url, "https://episode.example/")
        await runner.send(.closed)
    }

    func testClosingTrackInformationCancelsItsRead() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: TrackInformation(baseUrl: base.absoluteString), http: http)
        await runner.send(.open(feedGuid: "f", trackGuid: "t", group: .music))
        await http.waitForCalls(1)
        await runner.send(.closed)
        await http.answerAll(body: Self.informationTrack)
        _ = await http.waitForCompletions(1)
        let cancellations = await http.cancellations()
        XCTAssertEqual(cancellations, 1)
        let view = try await Self.listView(runner) { $0.state == .idle }
        XCTAssertNil(view.sheet)
        XCTAssertNil(view.emptyText)
    }

    private static let informationTrack = Data("""
        {"data":{"feed_guid":"f","track_guid":"t","title":"Episode","feed_title":"Show",
        "created_at":0,"updated_at":0,"explicit":false,"source_links":[
        {"entity_id":"t","entity_type":"track","extraction_path":"entity.link","link_type":"website",
        "observed_at":0,"position":0,"source":"rss","url_scheme_added":false,"url":"https://episode.example/"}]},
        "pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}
        """.utf8)

    private enum Scenario { case open, closed, paused, wake }

    private func checkSearch(_ scenario: Scenario) async throws {
        try await check(scenario, make: { SearchList(baseUrl: base.absoluteString, options: options) },
                        open: .open(text: "title"), paused: .appPaused, resumed: .appResumed(nowMs: 100),
                        states: { $0.scopes.map(\.state) },
                        titles: { $0.all.releases.map(\.title) + $0.all.tracks.map(\.title) + $0.all.publishers.map(\.title) },
                        expected: Array(repeating: ["Album Title", "Track Title", "Publisher Name"], count: 3).flatMap { $0 })
    }

    private func checkRecent(_ scenario: Scenario) async throws {
        try await check(scenario, make: { RecentFeedsList(baseUrl: base.absoluteString) },
                        open: .open(query: RecentFeedsQuery(artistKey: nil, medium: nil, limit: nil)),
                        paused: .appPaused, resumed: .appResumed(nowMs: 100),
                        states: { [$0.state] }, titles: { $0.rows.map(\.title) }, expected: ["Feed Title", "Second Feed"])
    }

    private func checkNames(_ scenario: Scenario) async throws {
        try await check(scenario, make: { ArtistNamesList(baseUrl: base.absoluteString) },
                        open: .open(prefix: "a"), paused: .appPaused, resumed: .appResumed(nowMs: 100),
                        states: { [$0.state] }, titles: { $0.rows.map(\.name) },
                        expected: ["A Sorted Artist", "A Sorted Publisher"])
    }

    func testStoredLiveSegmentEventBeforeOpen() throws {
        let defaults = UserDefaults(suiteName: "live-segment-\(UUID())")!
        let preferences = ListPreferences(defaults: defaults)
        XCTAssertNil(preferences.liveSegmentEvent(nowMs: 100, unixSecs: 200))
        XCTAssertEqual(LiveTabList(baseUrl: base.absoluteString).view(language: "en").segment, .music)
        for segment in [LiveSegment.myStations, .music, .podcasts] {
            preferences.setLiveSegment(segment)
            let restored = ListPreferences(defaults: defaults)
            let event = try XCTUnwrap(restored.liveSegmentEvent(nowMs: 100, unixSecs: 200))
            XCTAssertEqual(event, .segment(segment: segment, nowMs: 100, unixSecs: 200))
            let list = LiveTabList(baseUrl: base.absoluteString)
            XCTAssertTrue(list.update(event: event).isEmpty)
            XCTAssertEqual(list.view(language: "en").segment, segment)
        }
        defaults.set("unknown", forKey: "rainbrook.live.segment")
        XCTAssertNil(preferences.liveSegmentEvent(nowMs: 100, unixSecs: 200))
    }

    func testLiveRowAddsFeedStationAndUpdatesAdded() async throws {
        for segment in [LiveSegment.music, .podcasts] {
            let http = ControlledSearchHTTP()
            let runner = ListRunner(list: LiveTabList(baseUrl: base.absoluteString), http: http,
                                    clock: { 100 }, unixClock: { 1_710_299_000 },
                                    sleep: { _ in throw CancellationError() })
            await runner.send(.segment(segment: segment, nowMs: 100, unixSecs: 1_710_299_000))
            await runner.send(.open(feeds: ["feed-guid"],
                                    nowMs: 100, unixSecs: 1_710_299_000))
            await http.waitForCalls(segment == .music ? 3 : 2)
            let body = try data("live-items")
            await http.answerAll(body: body)
            let shown = try await Self.listView(runner) {
                let catalog = segment == .music ? $0.music : $0.podcasts
                return catalog.state == .idle && !catalog.liveNow.isEmpty
            }
            let catalog = segment == .music ? shown.music : shown.podcasts
            let row = try XCTUnwrap(catalog.liveNow.first)
            XCTAssertFalse(row.added)
            let stations = StationList(baseUrl: base.absoluteString)
            let result = stations.update(event: .addFeed(
                id: "station", feedGuid: row.feedGuid, group: row.group,
                liveItemGuid: row.id, title: row.title, imageUrl: row.imageUrl
            ))
            XCTAssertTrue(result.changed)
            XCTAssertNil(result.error)
            let station = try XCTUnwrap(stations.view(language: "en").rows.first)
            XCTAssertEqual(station.kind, .feed(group: row.group, feedGuid: row.feedGuid))
            XCTAssertEqual(station.name, row.title)
            XCTAssertEqual(station.imageUrl, row.imageUrl)
            XCTAssertTrue(station.candidates.isEmpty)
            XCTAssertTrue(stations.toJson().contains(row.id))
            await runner.send(.stations(feedGuids: stations.view(language: "en").feedGuids))
            let added = try await Self.listView(runner) {
                let catalog = segment == .music ? $0.music : $0.podcasts
                return catalog.liveNow.first?.added == true
            }
            let addedCatalog = segment == .music ? added.music : added.podcasts
            XCTAssertTrue(addedCatalog.startingSoon.allSatisfy(\.added))
            _ = stations.update(event: .delete(id: "station"))
            await runner.send(.stations(feedGuids: stations.view(language: "en").feedGuids))
            _ = try await Self.listView(runner) {
                let catalog = segment == .music ? $0.music : $0.podcasts
                return catalog.liveNow.first?.added == false
            }
            await runner.send(.closed)
        }
    }

    private func checkLive(_ scenario: Scenario) async throws {
        try await check(scenario, make: { LiveTabList(baseUrl: base.absoluteString) },
                        open: .open(feeds: ["feed-guid"], nowMs: 100, unixSecs: 1_710_299_000),
                        paused: .appPaused, resumed: .appResumed(nowMs: 100, unixSecs: 1_710_299_000),
                        states: { [$0.state, $0.music.state] },
                        titles: { ($0.music.liveNow + $0.music.startingSoon).map(\.title) },
                        expected: ["Tonight's Listening Party", "Tonight's Listening Party"])
    }

    /// Segment(myStations) before Open reads the followed sections (musicindex ADR 0140).
    private func checkMyStations(_ scenario: Scenario) async throws {
        try await check(scenario, make: { () -> LiveTabList in
                            let list = LiveTabList(baseUrl: base.absoluteString)
                            _ = list.update(event: .segment(segment: .myStations, nowMs: 100, unixSecs: 1_710_299_000))
                            return list
                        },
                        open: .open(feeds: ["feed-guid"], nowMs: 100, unixSecs: 1_710_299_000),
                        paused: .appPaused, resumed: .appResumed(nowMs: 100, unixSecs: 1_710_299_000),
                        states: { [$0.state] }, titles: { $0.liveNow.map(\.title) },
                        expected: ["Tonight's Listening Party"])
    }

    private func check<List: CrateList>(
        _ scenario: Scenario, make: () -> List, open: List.Event, paused: List.Event, resumed: List.Event,
        states: @escaping @Sendable (List.View) -> [ListState],
        titles: @escaping @Sendable (List.View) -> [String], expected: [String]
    ) async throws {
        let http = ControlledSearchHTTP()
        let clock = SearchClock(100)
        let timer = SearchSleep()
        let runner = ListRunner(list: make(), http: http, clock: { clock.read() },
                                unixClock: { 1_710_299_000 }, sleep: { try await timer.sleep($0) })
        let expectedURLs = make().update(event: open).compactMap { effect -> String? in
            if case .send(_, let url, _) = effect { url } else { nil }
        }.sorted()
        XCTAssertFalse(expectedURLs.isEmpty)
        let count = expectedURLs.count
        if scenario == .paused { await runner.send(paused) }
        await runner.send(open)
        if scenario == .paused {
            let before = await http.urls()
            XCTAssertTrue(before.isEmpty)
            await runner.send(resumed)
        }
        await http.waitForCalls(count)
        let urls = await http.urls()
        XCTAssertEqual(urls.map(\.absoluteString).sorted(), expectedURLs)
        if scenario == .closed { await runner.send(List.closed) }
        if scenario == .wake {
            await http.answerFirst(status: 429, retryAfter: "2", body: Data())
            let duration = await timer.waitForSleep()
            XCTAssertEqual(duration, .milliseconds(2_000))
            clock.set(2_100)
            await timer.wake()
            await http.waitForCalls(count + 1)
            let calls = await timer.count()
            XCTAssertEqual(calls, 1)
        }
        let bodies = try [
            "/v1/search": fixture(),
            "/v1/feeds/recent": data("recent-feeds"),
            "/v1/artist-names": data("artist-names"),
            "/v1/live-items": data("live-items"),
            "/podcast/v1/live-items": data("live-items")
        ]
        await http.answerAll(bodyFor: { bodies[$0.path]! })
        if scenario == .closed {
            let completed = await http.waitForCompletions(count)
            XCTAssertEqual(completed, count)
            await runner.send(List.clock(nowMs: clock.read(), unixSecs: 1_710_299_000))
            let result = try await Self.listView(runner) { states($0).allSatisfy { $0 == .idle } }
            XCTAssertTrue(titles(result).isEmpty)
            let cancellations = await http.cancellations()
            XCTAssertEqual(cancellations, count)
        } else {
            let result = try await Self.listView(runner) { states($0).allSatisfy { $0 == .idle } }
            XCTAssertEqual(titles(result), expected)
        }
        await runner.send(List.closed)
        await timer.wake()
    }

    private func data(_ name: String) throws -> Data {
        try Data(contentsOf: Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors/musicindex")!)
    }

    private static func listView<List: CrateList>(
        _ runner: ListRunner<List>, matching predicate: @escaping @Sendable (List.View) -> Bool
    ) async throws -> List.View {
        try await withThrowingTaskGroup(of: List.View.self) { group in
            group.addTask {
                for await view in await runner.views { if predicate(view) { return view } }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(for: .seconds(3))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }

    func testReopenedScreenKeepsSortAndPublishesViews() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.sort(sort: .zToA))
        await runner.send(.open(text: "first"))
        await http.waitForCalls(3)
        await runner.send(.closed)
        await http.answerAll(body: try fixture())
        _ = await http.waitForCompletions(3)
        _ = try await view(runner) { $0.scopes.allSatisfy { $0.rows.isEmpty } }
        await runner.send(.open(text: "second"))
        await http.waitForCalls(6)
        await http.answerAll(body: try fixture())
        let result = try await view(runner) { $0.scopes.allSatisfy { $0.state == .idle } }
        XCTAssertEqual(result.sort, .zToA)
        XCTAssertFalse(result.all.releases.isEmpty)
        await runner.send(.closed)
    }

    func testNetworkFailurePublishesFailedState() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.failAll()
        let result = try await view(runner) { $0.scopes.allSatisfy { if case .failed = $0.state { true } else { false } } }
        for scope in result.scopes {
            guard case .failed(let text, _) = scope.state else { return XCTFail("Expected failed state") }
            XCTAssertFalse(text.isEmpty)
        }
        await runner.send(.closed)
    }

    func testScopeCountTextAndVoiceOverName() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.answerAll(body: try fixture())
        let result = try await view(runner) { $0.scopes.allSatisfy { $0.state == .idle } }
        var scope = try XCTUnwrap(result.scopes.first { $0.scope == .tracks })
        XCTAssertEqual(scope.countText, "\(scope.rows.count)+")
        XCTAssertEqual(scope.countLabel, "Tracks, \(scope.rows.count) or more results")
        scope.hasMore = false
        XCTAssertEqual(scope.countText, "\(scope.rows.count)")
        XCTAssertEqual(scope.countLabel, "Tracks, \(scope.rows.count) results")
        scope.rows = []
        XCTAssertEqual(scope.countText, "0")
        XCTAssertEqual(scope.countLabel, "Tracks, 0 results")
        scope.hasMore = true
        XCTAssertNil(scope.countText)
        XCTAssertEqual(scope.countLabel, "Tracks")
        await runner.send(.closed)
    }

    func testScopeCountLabelUsesThePluralRule() {
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 0, hasMore: false), "Tracks, 0 results")
        // A Linux test has no catalog, so it sees the key. The catalog gives "Tracks, 1 result", and the guard of
        // musicindex ADR 0162 R-LANG-4 needs the form for one.
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 1, hasMore: false), "Tracks, 1 results")
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 12, hasMore: false), "Tracks, 12 results")
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 1, hasMore: true),
                       "Tracks, 1 or more results")
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 20, hasMore: true),
                       "Tracks, 20 or more results")
    }
}

private final class SearchClock: @unchecked Sendable {
    private let lock = NSLock()
    private var value: UInt64
    init(_ value: UInt64 = 0) { self.value = value }
    func read() -> UInt64 { lock.withLock { value } }
    func set(_ value: UInt64) { lock.withLock { self.value = value } }
}

private actor ControlledSearchHTTP: MusicIndexHTTP {
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.unsupportedURL)
    }

    private typealias Answer = (status: Int, retryAfter: String?, body: Data)
    private var requests: [URL] = []
    private var pending: [(URL, CheckedContinuation<Answer, Error>)] = []
    private var completionWaiters: [(Int, CheckedContinuation<Int, Never>)] = []
    private var completed = 0
    private var canceled = 0

    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        requests.append(url)
        let result = try await withCheckedThrowingContinuation { continuation in
            pending.append((url, continuation))
        }
        if Task.isCancelled { canceled += 1 }
        completed += 1
        let ready = completionWaiters.filter { completed >= $0.0 }
        completionWaiters.removeAll { completed >= $0.0 }
        for (_, waiter) in ready { waiter.resume(returning: completed) }
        return result
    }

    func urls() -> [URL] { requests }
    func cancellations() -> Int { canceled }
    /// A request that does not come fails the test and does not stop the test run.
    func waitForCalls(_ count: Int, file: StaticString = #filePath, line: UInt = #line) async {
        for _ in 0..<1_500 {
            if requests.count >= count { return }
            try? await Task.sleep(for: .milliseconds(2))
        }
        XCTFail("Expected \(count) requests, got \(requests.count)", file: file, line: line)
    }
    func waitForCompletions(_ count: Int) async -> Int {
        if completed >= count { return completed }
        return await withCheckedContinuation { completionWaiters.append((count, $0)) }
    }
    func answerFirst(status: Int, retryAfter: String?, body: Data) {
        pending.removeFirst().1.resume(returning: (status, retryAfter, body))
    }
    func answerAll(body: Data) {
        answerAll(bodyFor: { _ in body })
    }
    func answerAll(bodyFor: @Sendable (URL) -> Data) {
        let current = pending
        pending = []
        for (url, continuation) in current { continuation.resume(returning: (200, nil, bodyFor(url))) }
    }
    /// Fails each pending request and then its repeat. musicindex ADR 0125 R-API-4: the crate sends a read again
    /// one time after a transport error.
    func failAll(file: StaticString = #filePath, line: UInt = #line) async {
        let current = pending
        pending = []
        for (_, continuation) in current { continuation.resume(throwing: URLError(.notConnectedToInternet)) }
        var repeats = current.map(\.0)
        for _ in 0..<1_500 where !repeats.isEmpty {
            for index in pending.indices.reversed() {
                guard let found = repeats.firstIndex(of: pending[index].0) else { continue }
                repeats.remove(at: found)
                pending.remove(at: index).1.resume(throwing: URLError(.notConnectedToInternet))
            }
            if !repeats.isEmpty { try? await Task.sleep(for: .milliseconds(2)) }
        }
        XCTAssertTrue(repeats.isEmpty, "musicindex ADR 0125 R-API-4: no repeat of \(repeats)", file: file, line: line)
    }
}

private actor SearchSleep {
    private var duration: Duration?
    private var sleeper: CheckedContinuation<Void, Never>?
    private var observer: CheckedContinuation<Duration, Never>?
    private var calls = 0

    func sleep(_ duration: Duration) async throws {
        calls += 1
        self.duration = duration
        await withCheckedContinuation { continuation in
            sleeper = continuation
            observer?.resume(returning: duration)
            observer = nil
        }
    }
    func waitForSleep() async -> Duration {
        if let duration { return duration }
        return await withCheckedContinuation { observer = $0 }
    }
    func wake() { sleeper?.resume(); sleeper = nil }
    func count() -> Int { calls }
}

extension SearchListRunnerTests {
    func testNodeOptionsReadAndNetworkFailureDefaults() async throws {
        let body = Data(#"{"capabilities":["search_exclusion_only","search_medium","search_role_filter","playlist_links"],"include_params":{"feed_list":["link_facts"]}}"#.utf8)
        let http = FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: body)])
        let client = MusicIndexClient(http: http, base: base, scene: await SceneActivity(isActive: true))
        let read = await client.openNodeOptions()?.options
        let options = try XCTUnwrap(read)
        XCTAssertEqual(options, nodeOptions(status: 200, body: body))
        XCTAssertTrue(options.list.playlistLinks)
        XCTAssertTrue(options.linkFacts)
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.map(\.absoluteString), [nodeOptionsUrl(baseUrl: base.absoluteString)])
        let failed = MusicIndexClient(http: FailedOptionsHTTP(), scene: await SceneActivity(isActive: true))
        let view = await failed.openNodeOptions()
        XCTAssertNotNil(view)
        XCTAssertNil(view?.options)
    }

    /// musicindex ADR 0125 R-API-4: the crate owns the wait of the options read. It stops no other read.
    func testA429AnswerOfTheOptionsStopsNoOtherRead() async throws {
        let http = FakeMusicIndexHTTP([
            .init(status: 429, retryAfter: "30", body: Data()),
            .init(status: 200, retryAfter: nil, body: Data(#"{"data":{"feed_guid":"f","title":"Feed"}}"#.utf8))
        ])
        let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
        let read = Task { await client.openNodeOptions() }
        while await http.callCount() < 1 { await Task.yield() }
        try await Task.sleep(for: .milliseconds(50))
        let feed = try await client.playFeed(guid: "f", group: .music, now: 11)
        XCTAssertEqual(feed?.title, "Feed")
        read.cancel()
        _ = await read.value
    }
}

private struct FailedOptionsHTTP: MusicIndexHTTP {
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.unsupportedURL)
    }

    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.notConnectedToInternet)
    }
}

extension SearchListRunnerTests {
    func testRecentFilterUsesRecordedNodeFieldsAndCanTurnOff() async {
        let body = Data(#"{"capabilities":["search_medium"],"include_params":{"feed_list":[]}}"#.utf8)
        let http = FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: body)])
        let client = MusicIndexClient(http: http, base: base, scene: await SceneActivity(isActive: true))
        let read = await client.openNodeOptions()?.options
        let options = read ?? MusicIndexClient.defaultNodeOptions
        let list = RecentFeedsList(baseUrl: base.absoluteString)
        let runner = ListRunner(list: list, http: http)
        await runner.send(.filter(filter: ListFilter(showExplicit: true, text: "-host:wavlake.com", fields: options.filterFields)))
        await runner.send(.appPaused)
        await runner.send(.open(query: RecentFeedsQuery(artistKey: nil, medium: nil, limit: nil)))
        guard case .partial(let missing, let note) = list.view(language: "en").filter else {
            return XCTFail("Expected the partial filter state")
        }
        XCTAssertEqual(missing, ["-host:"])
        XCTAssertFalse(note.isEmpty)
        await runner.send(.filter(filter: nil))
        XCTAssertEqual(list.view(language: "en").filter, .off)
        await runner.send(.closed)
    }

    @MainActor
    func testBoundRunnerReceivesSavedTextAndNodeFieldChanges() async throws {
        let model = SavedCatalogFilter(defaults: UserDefaults(suiteName: "filter-runner-\(UUID())")!)
        model.save("-host:wavlake.com")
        let list = RecentFeedsList(baseUrl: base.absoluteString)
        let runner = ListRunner(list: list, http: FailedOptionsHTTP())
        await runner.bindFilter(model)
        await runner.send(.appPaused)
        await runner.send(.open(query: RecentFeedsQuery(artistKey: nil, medium: nil, limit: nil)))
        guard case .partial = list.view(language: "en").filter else { return XCTFail("Expected a partial filter") }
        let stream = await runner.views
        model.setFields(FilterFields(search: [:], lists: ["feeds/recent": ["feed": ["not_host"]]]))
        for await view in stream where view.filter == .full { break }
        XCTAssertEqual(list.view(language: "en").filter, .full)
        model.save("")
        let next = await runner.views
        for await view in next where view.filter == .off { break }
        XCTAssertEqual(list.view(language: "en").filter, .off)
        await runner.send(.closed)
    }
}

/// A page with no visible row does not stop a result tab, and a failed page does.
extension SearchListRunnerTests {
    /// A publisher page. A row whose only agreed role is `artist` does not show in the scope Backstage.
    private func publishers(_ rows: [(id: String, role: String)], next: String?) -> Data {
        publishers(roles: rows.map { (id: $0.id, roles: [$0.role]) }, next: next)
    }

    private func publishers(roles rows: [(id: String, roles: [String])], next: String?) -> Data {
        let data = rows.map {
            let roles = $0.roles.map { #""\#($0)""# }.joined(separator: ",")
            return #"{"entity_type":"publisher","entity_id":"\#($0.id)","rank":-1,"quality_score":0,"title":"\#($0.id)","stated_rels":[\#(roles)],"agreed_roles":[\#(roles)]}"#
        }.joined(separator: ",")
        let cursor = next.map { #""cursor":"\#($0)","has_more":true"# } ?? #""has_more":false"#
        return Data(#"{"data":[\#(data)],"pagination":{\#(cursor)},"meta":{"api_version":"v1","node_pubkey":"test"}}"#.utf8)
    }

    private func cursors(_ http: ControlledSearchHTTP) async -> [String] {
        await http.urls().compactMap {
            URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "cursor" }?.value
        }
    }

    private func backstage(
        _ runner: SearchListRunner, matching predicate: @escaping @Sendable (SearchListScopeView) -> Bool
    ) async throws -> SearchListScopeView {
        let result = try await view(runner) { $0.scopes.first { $0.scope == .backstage }.map(predicate) ?? false }
        return try XCTUnwrap(result.scopes.first { $0.scope == .backstage })
    }

    /// musicindex ADR 0158 R-AGREED-3 item 1: Backstage holds each feed with an agreed role that is not `artist`. A
    /// feed with `artist` and a second agreed role is in the two scopes.
    func testBackstageHoldsEachAgreedRoleThatIsNotArtist() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.answerAll(body: publishers(roles: [
            ("a1", ["artist"]), ("s1", ["studio"]), ("l1", ["label"]), ("m1", ["artist", "studio"]),
        ], next: nil))
        let shown = try await view(runner) { $0.scopes.allSatisfy { $0.state == .idle } }
        func ids(_ scope: SearchListScope) -> Set<String> {
            Set(shown.scopes.first { $0.scope == scope }?.rows.map(\.entityId) ?? [])
        }
        XCTAssertEqual(ids(.backstage), ["s1", "l1", "m1"])
        XCTAssertEqual(ids(.artists), ["a1", "m1"])
        await runner.send(.closed)
    }

    func testTwoPagesWithNoVisibleRowLoadTheThirdPage() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.show(.backstage)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.answerAll(body: publishers([("a1", "artist")], next: "p2"))
        await http.waitForCalls(4)
        await http.answerAll(body: publishers([("a2", "artist")], next: "p3"))
        await http.waitForCalls(5)
        await http.answerAll(body: publishers([("l1", "label")], next: "p4"))
        let shown = try await backstage(runner) { $0.state == .idle }
        XCTAssertEqual(shown.rows.map(\.id).count, 1)
        XCTAssertTrue(shown.canLoadMore)
        let sent = await cursors(http)
        XCTAssertEqual(sent, ["p2", "p3"], "A visible row stops the automatic loads.")
        await runner.send(.closed)
    }

    func testAFailedPageStopsTheAutomaticLoads() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.show(.backstage)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.answerAll(body: publishers([("a1", "artist")], next: "p2"))
        await http.waitForCalls(4)
        await http.failAll()
        let failed = try await backstage(runner) { if case .failed = $0.state { true } else { false } }
        XCTAssertTrue(failed.canLoadMore, "The crate permits a load of the failed page.")
        await runner.show(.backstage)
        await runner.send(.clock(nowMs: 100))
        let sent = await cursors(http)
        XCTAssertEqual(sent, ["p2", "p2"], "The page and its one repeat after the transport error.")
        await runner.send(.closed)
    }

    func testASelectedTabContinuesPagesThatLoadedBefore() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.answerAll(body: publishers([("a1", "artist")], next: "p2"))
        _ = try await backstage(runner) { $0.state == .idle }
        let before = await cursors(http)
        XCTAssertEqual(before, [], "All does not load a second page.")
        await runner.show(.backstage)
        await http.waitForCalls(4)
        await http.answerAll(body: publishers([], next: nil))
        let ended = try await backstage(runner) { $0.state == .idle }
        XCTAssertFalse(ended.hasMore)
        let sent = await cursors(http)
        XCTAssertEqual(sent, ["p2"])
        await runner.send(.closed)
    }

    func testAPageWithNoNewVisibleRowContinuesAtTheEndOfTheRows() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.show(.backstage)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.answerAll(body: publishers([("l1", "label")], next: "p2"))
        let first = try await backstage(runner) { $0.state == .idle }
        await runner.reachedEnd(of: first)
        await http.waitForCalls(4)
        await http.answerAll(body: publishers([("a1", "artist")], next: "p3"))
        await http.waitForCalls(5)
        await http.answerAll(body: publishers([("l2", "label")], next: "p4"))
        let second = try await backstage(runner) { $0.state == .idle }
        XCTAssertEqual(second.rows.count, 2)
        let sent = await cursors(http)
        XCTAssertEqual(sent, ["p2", "p3"])
        await runner.send(.closed)
    }
}

/// musicindex ADR 0157 R-NODE-1 item 3 and musicindex-lib 02dcc4a: a node base can have a path.
extension SearchListRunnerTests {
    func testEachRequestURLKeepsThePathOfTheBase() async throws {
        let base = "https://example.org/mi"
        let http = ControlledSearchHTTP()
        let search = SearchListRunner(http: http, base: URL(string: base)!, options: options, sleep: { _ in
            throw CancellationError()
        })
        await search.send(.open(text: "title"))
        await http.waitForCalls(3)
        let backstage = ListRunner(list: ArtistBrowseList.backstage(baseUrl: base, options: Self.sortOptions), http: http)
        let artists = ListRunner(list: ArtistBrowseList(baseUrl: base, options: Self.sortOptions), http: http)
        let recent = ListRunner(list: RecentFeedsList(baseUrl: base), http: http)
        let tracks = ListRunner(list: RecentTracksList(baseUrl: base), http: http)
        await backstage.send(.open)
        await artists.send(.open)
        await recent.send(.open(query: RecentFeedsQuery(artistKey: nil, medium: nil, limit: nil)))
        await tracks.send(.open)
        await http.waitForCalls(7)
        let guid = "917393e3-1b1e-5cef-ace4-edaa54e1f810"
        let addresses = await http.urls().map(\.absoluteString) + [
            nodeOptionsUrl(baseUrl: base),
            try XCTUnwrap(playFeedUrl(baseUrl: base, feedGuid: guid, group: .music)),
            try XCTUnwrap(boostTrackValueUrl(base: base, feedGuid: guid, trackGuid: "t1", group: .music)),
        ]
        XCTAssertEqual(addresses.count, 10)
        for address in addresses {
            XCTAssertTrue(address.hasPrefix("https://example.org/mi/v1/"), "\(address) drops the path of the base.")
        }
        await http.failAll()
        for runner in [backstage, artists] { await runner.send(.closed) }
        await recent.send(.closed)
        await tracks.send(.closed)
        await search.send(.closed)
    }
}

extension SearchListRunnerTests {
    private func recentPage(_ ids: [String], next: String?) -> Data {
        let rows = ids.map { #"{"feed_guid":"\#($0)","title":"\#($0)","feed_url":"https://example.com/\#($0)","raw_medium":"music","copy_count":0,"created_at":0,"updated_at":0,"explicit":false}"# }.joined(separator: ",")
        let pagination = next.map { #""has_more":true,"cursor":"\#($0)""# } ?? #""has_more":false"#
        return Data(#"{"data":[\#(rows)],"pagination":{\#(pagination)},"meta":{"api_version":"v1","node_pubkey":"test"}}"#.utf8)
    }

    @MainActor
    func testArtistBrowseRunnerReadsTwoPagesWithSavedFilter() async throws {
        let model = SavedCatalogFilter(defaults: UserDefaults(suiteName: "browse-runner-\(UUID())")!)
        model.setFields(FilterFields(search: [:], lists: ["artist-names": ["feed": ["not_host"], "publisher": ["not_host"]]]))
        model.save("-host:wavlake.com")
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: ArtistBrowseList(baseUrl: base.absoluteString, options: Self.sortOptions), http: http)
        await runner.bindFilter(model)
        await runner.send(.open)
        await http.waitForCalls(1)
        let first = Data(String(decoding: try data("artist-names"), as: UTF8.self)
            .replacingOccurrences(of: "\"kind\": \"publisher\",", with: "\"kind\": \"publisher\", \"agreed_roles\": [\"artist\"], \"two_way_link_count\": 1,").utf8)
        let page = String(decoding: first, as: UTF8.self)
            .replacingOccurrences(of: "\"cursor\": null, \"has_more\": false", with: "\"cursor\": \"next\", \"has_more\": true")
        await http.answerAll(body: Data(page.utf8))
        let shown = try await Self.listView(runner) { $0.state == .idle && $0.rows.count == 2 }
        XCTAssertEqual(shown.rows.map(\.name), ["A Sorted Artist", "A Sorted Publisher"])
        await runner.send(.loadMore)
        await http.waitForCalls(2)
        let second = String(decoding: first, as: UTF8.self)
            .replacingOccurrences(of: "A Sorted", with: "B Sorted")
            .replacingOccurrences(of: "a sorted artist", with: "b sorted artist")
            .replacingOccurrences(of: "publisher-guid", with: "second-publisher")
        await http.answerAll(body: Data(second.utf8))
        let finished = try await Self.listView(runner) { $0.state == .idle && !$0.hasMore }
        XCTAssertEqual(finished.rows.count, 4)
        let urls = await http.urls()
        XCTAssertEqual(urls.count, 2)
        for url in urls {
            XCTAssertEqual(url.path, "/v1/artist-names")
            XCTAssertTrue(URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
                .contains(URLQueryItem(name: "not_host", value: "wavlake.com")))
        }
        XCTAssertTrue(URLComponents(url: urls[1], resolvingAgainstBaseURL: false)!.queryItems!
            .contains(URLQueryItem(name: "cursor", value: "next")))
        await runner.send(.closed)
    }

    private func tracksPage(_ ids: [String], next: String?) -> Data {
        let rows = ids.map { #"{"track_guid":"\#($0)","feed_guid":"f-\#($0)","title":"\#($0)","feed_title":"Release","created_at":1,"track_artist":"Ada","duration_secs":90}"# }.joined(separator: ",")
        let pagination = next.map { #""has_more":true,"cursor":"\#($0)""# } ?? #""has_more":false"#
        return Data(#"{"data":[\#(rows)],"pagination":{\#(pagination)},"meta":{"api_version":"v1","node_pubkey":"test"}}"#.utf8)
    }

    @MainActor
    func testRecentTracksRunnerReadsTwoPagesWithSavedFilter() async throws {
        let model = SavedCatalogFilter(defaults: UserDefaults(suiteName: "recent-tracks-\(UUID())")!)
        model.setFields(FilterFields(search: [:], lists: ["recent-tracks": ["track": ["not_host"]]]))
        model.save("-host:wavlake.com")
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: RecentTracksList(baseUrl: base.absoluteString), http: http)
        await runner.bindFilter(model)
        await runner.send(.open)
        await http.waitForCalls(1)
        await http.answerAll(body: tracksPage(["one"], next: "next"))
        let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertEqual(first.rows.first?.lines.map { RowLineText($0).visible }, ["Ada · 1:30"])
        XCTAssertEqual(first.rows.first?.target.route, .release(feedGuid: "f-one", title: "Release"))
        await runner.send(.loadMore)
        await http.waitForCalls(2)
        await http.answerAll(body: tracksPage(["two"], next: nil))
        let final = try await Self.listView(runner) { $0.state == .idle && !$0.hasMore }
        XCTAssertEqual(final.rows.map(\.id), ["track:f-one:one", "track:f-two:two"])
        let urls = await http.urls()
        XCTAssertEqual(urls.map(\.path), ["/v1/recent-tracks", "/v1/recent-tracks"])
        let cursors = urls.map {
            URLComponents(url: $0, resolvingAgainstBaseURL: false)!.queryItems!.first { $0.name == "cursor" }?.value
        }
        XCTAssertEqual(cursors, [nil, "next"])
        for url in urls {
            XCTAssertTrue(URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
                .contains(URLQueryItem(name: "not_host", value: "wavlake.com")))
        }
        await runner.send(.closed)
    }

    @MainActor
    func testArtistReleasesKeepFilterAndRowsWhenPageReturns() async throws {
        let model = SavedCatalogFilter(defaults: UserDefaults(suiteName: "artist-releases-\(UUID())")!)
        model.save("-host:wavlake.com")
        let http = ControlledSearchHTTP()
        let client = MusicIndexClient(http: http, base: base, savedFilter: model, scene: await SceneActivity(isActive: true))
        let optionsTask = Task { await client.openNodeOptions() }
        await http.waitForCalls(1)
        await http.answerAll(body: Data(#"{"capabilities":["artist_newest","artist_role_filter","artist_row_release_artist"],"list_filters":{"feeds/recent":{"feed":["not_host"]}}}"#.utf8))
        let options = await optionsTask.value?.options
        XCTAssertEqual(options?.artistNewest, true)
        let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
        await runner.bindFilter(model)
        let query = RecentFeedsQuery(artistKey: "Artist & label", medium: "music", limit: nil)
        await runner.send(.open(query: query))
        await http.waitForCalls(2)
        await http.answerAll(body: recentPage(["one"], next: "next"))
        let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertEqual(first.filter, .full)
        await runner.reachedEnd(of: first)
        await http.waitForCalls(3)
        await http.answerAll(body: recentPage(["two"], next: nil))
        let final = try await Self.listView(runner) { $0.state == .idle && !$0.hasMore }
        XCTAssertEqual(final.rows.map(\.feedGuid), ["one", "two"])
        await runner.send(.open(query: query))
        let reopened = try await Self.listView(runner) { $0.state == .idle }
        XCTAssertEqual(reopened.rows, final.rows)
        let urls = await http.urls()
        XCTAssertEqual(urls.count, 3)
        for url in urls.dropFirst() {
            let params = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            XCTAssertTrue(params.contains(URLQueryItem(name: "artist_key", value: "Artist & label")))
            XCTAssertTrue(params.contains(URLQueryItem(name: "medium", value: "music")))
            XCTAssertTrue(params.contains(URLQueryItem(name: "not_host", value: "wavlake.com")))
        }
        await runner.send(.closed)
    }

    func testRecentFeedsContinueEmptyAndDuplicatePagesAtVisibleEnd() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
        await runner.send(.open(query: RecentFeedsQuery(artistKey: "artist", medium: "music", limit: nil)))
        await http.waitForCalls(1)
        await http.answerAll(body: recentPage([], next: "p2"))
        await http.waitForCalls(2)
        await http.answerAll(body: recentPage(["one"], next: "p3"))
        let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        await runner.reachedEnd(of: first)
        await http.waitForCalls(3)
        await http.answerAll(body: recentPage(["one"], next: "p4"))
        await http.waitForCalls(4)
        await http.answerAll(body: recentPage([], next: "p5"))
        await http.waitForCalls(5)
        await http.answerAll(body: recentPage(["two"], next: nil))
        let final = try await Self.listView(runner) { $0.state == .idle && !$0.hasMore }
        XCTAssertEqual(final.rows.map(\.feedGuid), ["one", "two"])
        let urls = await http.urls()
        XCTAssertEqual(urls.count, 5)
        await runner.send(.closed)
    }

    func testRecentFeedsFailureWaitsForPersonAndOpenRetries() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
        let query = RecentFeedsQuery(artistKey: "artist", medium: "music", limit: nil)
        await runner.send(.open(query: query))
        await http.waitForCalls(1)
        await http.answerAll(body: recentPage(["one"], next: "p2"))
        let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        await runner.reachedEnd(of: first)
        await http.waitForCalls(2)
        await http.failAll()
        let failed = try await Self.listView(runner) { if case .failed = $0.state { true } else { false } }
        XCTAssertTrue(failed.canLoadMore)
        await runner.send(.clock(nowMs: 100))
        let before = await http.urls()
        XCTAssertEqual(before.count, 3)
        await runner.send(.open(query: query))
        await http.waitForCalls(4)
        await http.answerAll(body: recentPage(["two"], next: nil))
        let final = try await Self.listView(runner) { $0.state == .idle && !$0.hasMore }
        XCTAssertEqual(final.rows.map(\.feedGuid), ["one", "two"])
        await runner.send(.closed)
    }

    func testRecentFilterChangeRejectsOldRowsAndClearsNote() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
        let filter = ListFilter(showExplicit: true, text: "-host:wavlake.com", fields: FilterFields(search: [:], lists: [:]))
        await runner.send(.filter(filter: filter))
        await runner.send(.open(query: RecentFeedsQuery(artistKey: "artist", medium: "music", limit: nil)))
        await http.waitForCalls(1)
        await http.answerAll(body: recentPage(["one"], next: nil))
        let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertNotNil(FilterStateText.line(first.filter))
        await runner.send(.filter(filter: nil))
        await http.waitForCalls(2)
        await http.failAll()
        let failed = try await Self.listView(runner) { if case .failed = $0.state { true } else { false } }
        XCTAssertTrue(failed.rows.isEmpty)
        XCTAssertNil(FilterStateText.line(failed.filter))
        await runner.send(.closed)
    }
}

extension SearchListRunnerTests {
    func testRecentFilterChangeRejectsLateResponse() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
        let fields = FilterFields(search: [:], lists: [:])
        await runner.send(.filter(filter: ListFilter(showExplicit: true, text: "-host:first.example", fields: fields)))
        await runner.send(.open(query: RecentFeedsQuery(artistKey: "artist", medium: "music", limit: nil)))
        await http.waitForCalls(1)
        await runner.send(.filter(filter: ListFilter(showExplicit: true, text: "-host:second.example", fields: fields)))
        await http.waitForCalls(2)
        await http.answerFirst(status: 200, retryAfter: nil, body: recentPage(["old"], next: nil))
        _ = await http.waitForCompletions(1)
        await http.failAll()
        let failed = try await Self.listView(runner) { if case .failed = $0.state { true } else { false } }
        XCTAssertTrue(failed.rows.isEmpty)
        await runner.send(.closed)
    }
}

/// The runner asks the crate after each event (ADR 0050 items 18 and 24). A page with no new row keeps the edge.
extension SearchListRunnerTests {
    private func artistPage(_ names: [String], next: String?) -> Data {
        let rows = names.map { #"{"kind":"name","name":"\#($0)","sort_name":"\#($0.lowercased())","key":"\#($0)","feed_guid":null,"image_url":null,"release_count":1,"newest_release_at":1}"# }.joined(separator: ",")
        let pagination = next.map { #""has_more":true,"cursor":"\#($0)""# } ?? #""has_more":false,"cursor":null"#
        return Data(#"{"data":[\#(rows)],"pagination":{\#(pagination)},"meta":{"api_version":"v1","node_pubkey":"test"}}"#.utf8)
    }

    func testArtistsContinueAtTheEndAndStopAtARepeatedPage() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: ArtistBrowseList(baseUrl: base.absoluteString, options: Self.sortOptions), http: http)
        await runner.send(.open)
        await http.waitForCalls(1)
        await http.answerAll(body: artistPage(["Ada"], next: "p2"))
        let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        let before = await http.urls()
        XCTAssertEqual(before.count, 1, "The list does not continue before the person sees its end.")
        await runner.reachedEnd(of: first)
        await http.waitForCalls(2)
        await http.answerAll(body: artistPage(["Ada"], next: "p3"))
        await http.waitForCalls(3)
        await http.answerAll(body: artistPage(["Bob"], next: "p4"))
        let second = try await Self.listView(runner) { $0.state == .idle && $0.rows.count == 2 }
        await runner.reachedEnd(of: second)
        await http.waitForCalls(4)
        await http.answerAll(body: artistPage(["Bob"], next: "p4"))
        let stopped = try await Self.listView(runner) { $0.state == .idle }
        XCTAssertEqual(stopped.rows.map(\.name), ["Ada", "Bob"])
        let after = await http.urls()
        XCTAssertEqual(after.count, 4)
        await runner.send(.closed)
    }

    /// The options of a node that can sort the artists.
    private static let sortOptions = nodeOptions(
        status: 200, body: Data(#"{"capabilities":["artist_newest","artist_role_filter","artist_row_release_artist","sort"]}"#.utf8))

    func testANewSortForgetsTheEndThatThePersonSaw() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: ArtistBrowseList(baseUrl: base.absoluteString, options: Self.sortOptions), http: http)
        await runner.send(.open)
        await http.waitForCalls(1)
        await http.answerAll(body: artistPage(["Ada", "Bob"], next: "p2"))
        let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        await runner.reachedEnd(of: first)
        await http.waitForCalls(2)
        await http.answerAll(body: artistPage(["Cid"], next: "p3"))
        _ = try await Self.listView(runner) { $0.state == .idle && $0.rows.count == 3 }
        await runner.send(.lists(selections: readListSelections(json: nil, browseLayout: .rows)
            .selectSort(list: .browseArtists, sort: .newest)))
        await http.waitForCalls(3)
        await http.answerAll(body: artistPage(["Cid", "Bob"], next: "n2"))
        let newest = try await Self.listView(runner) { !$0.rows.isEmpty }
        XCTAssertEqual(newest.rows.map(\.name), ["Cid", "Bob"])
        XCTAssertEqual(newest.state, .idle, "The same last row as before the sort is not a seen end.")
        let urls = await http.urls()
        XCTAssertEqual(urls.count, 3)
        await runner.send(.closed)
    }

    func testArtistsContinueAtTheStartAfterAJump() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: ArtistBrowseList(baseUrl: base.absoluteString, options: Self.sortOptions), http: http)
        await runner.send(.open)
        await http.waitForCalls(1)
        await http.answerAll(body: artistPage(["Ada"], next: "p2"))
        _ = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        await runner.send(.jump(letter: "M"))
        await http.waitForCalls(2)
        await http.answerAll(body: artistPage(["Mia", "Moe"], next: nil))
        let jumped = try await Self.listView(runner) { $0.state == .idle && $0.rows.count == 2 }
        XCTAssertTrue(jumped.showsLetterRail)
        let before = await http.urls()
        XCTAssertEqual(before.count, 2, "The list does not continue before the person sees its start.")
        await runner.reachedStart(of: jumped)
        await http.waitForCalls(3)
        await http.answerAll(body: artistPage(["Mia"], next: "e2"))
        await http.waitForCalls(4)
        await http.answerAll(body: artistPage(["Lou"], next: "e3"))
        let earlier = try await Self.listView(runner) { $0.earlierState == .idle && $0.rows.count == 3 }
        XCTAssertEqual(earlier.groups.map(\.letter), ["L", "M"])
        XCTAssertEqual(earlier.groups.map { earlier.rows(of: $0).map(\.name) }, [["Lou"], ["Mia", "Moe"]])
        await runner.reachedStart(of: jumped)
        let late = try await Self.listView(runner) { _ in true }
        XCTAssertEqual(late.earlierState, .idle, "A row of the old list starts no load after the earlier rows came in.")
        await runner.reachedStart(of: earlier)
        await http.waitForCalls(5)
        await http.answerAll(body: artistPage(["Lou"], next: "e3"))
        let stopped = try await Self.listView(runner) { $0.earlierState == .idle }
        XCTAssertEqual(stopped.rows.map(\.name), ["Lou", "Mia", "Moe"])
        let after = await http.urls()
        XCTAssertEqual(after.count, 5)
        await runner.send(.closed)
    }

    func testTracksContinueAtTheEndAndStopAtARepeatedPage() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: RecentTracksList(baseUrl: base.absoluteString), http: http)
        await runner.send(.open)
        await http.waitForCalls(1)
        await http.answerAll(body: tracksPage(["one"], next: "p2"))
        let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        await runner.reachedEnd(of: first)
        await http.waitForCalls(2)
        await http.answerAll(body: tracksPage(["one"], next: "p3"))
        await http.waitForCalls(3)
        await http.answerAll(body: tracksPage(["one"], next: "p3"))
        let stopped = try await Self.listView(runner) { $0.state == .idle }
        XCTAssertEqual(stopped.rows.map(\.id), ["track:f-one:one"])
        let urls = await http.urls()
        XCTAssertEqual(urls.count, 3)
        await runner.send(.closed)
    }
}

/// The browse lists of Search: the list of a tab, **Try Again** and a list that does not show.
extension SearchListRunnerTests {
    private func names(_ rows: [(id: String, role: String)], next: String?) -> Data {
        let data = rows.map {
            #"{"kind":"publisher","key":"\#($0.id)","feed_guid":"\#($0.id)","name":"\#($0.id)","sort_name":"\#($0.id)","agreed_roles":["\#($0.role)"],"two_way_link_count":1}"#
        }.joined(separator: ",")
        let cursor = next.map { #""cursor":"\#($0)","has_more":true"# } ?? #""has_more":false"#
        return Data(#"{"data":[\#(data)],"pagination":{\#(cursor),"limit":200},"meta":{"api_version":"1","node_pubkey":"node"}}"#.utf8)
    }

    /// A page of `GET /v1/feeds/by-name`, the route of the Backstage list with the sort A to Z.
    private func feeds(_ rows: [(id: String, role: String)], next: String?) -> Data {
        let data = rows.map {
            #"{"feed_guid":"\#($0.id)","title":"\#($0.id)","sort_name":"\#($0.id)","feed_url":"https://feeds.example/\#($0.role)","raw_medium":"publisher","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"agreed_roles":["\#($0.role)"],"two_way_link_count":1,"two_way_playlist_link_count":0}"#
        }.joined(separator: ",")
        let cursor = next.map { #""cursor":"\#($0)","has_more":true"# } ?? #""has_more":false"#
        return Data(#"{"data":[\#(data)],"pagination":{\#(cursor),"limit":200},"meta":{"api_version":"1","node_pubkey":"node"}}"#.utf8)
    }

    /// The options of a node that lists the agreed role filter for the search and for the publisher name list.
    private var agreedRoleNode: NodeOptions {
        nodeOptions(status: 200, body: Data(#"{"capabilities":["artist_newest"],"search_filters":{"publisher":["agreed_role_other_than"]},"list_filters":{"feeds/by-name":{"publisher":["agreed_role_other_than"]}}}"#.utf8))
    }

    /// musicindex ADR 0158 R-AGREED-3 items 1 and 4: the first selection of **Backstage** opens the Backstage list of
    /// the crate, and a second selection keeps that list. Stophammer ADR 0133: the list sends the agreed role filter to
    /// a node that lists it. Rainbrook ADR 0050 item 19: a curator row opens the curator page.
    @MainActor
    func testTheBackstageSelectionOpensItsOwnListOneTime() async throws {
        let filter = SavedCatalogFilter(defaults: UserDefaults(suiteName: "backstage-\(UUID())")!)
        let http = ControlledSearchHTTP()
        let lists = ArtistBrowseRunners()
        XCTAssertNil(lists.runner(for: .backstage))
        XCTAssertTrue(agreedRoleNode.browseAgreedRoleOtherThan)
        let opened = await lists.open(.backstage, baseUrl: base.absoluteString, options: agreedRoleNode, http: http,
                                      filter: filter, scene: SceneActivity(isActive: true))
        let runner = try XCTUnwrap(opened)
        await http.waitForCalls(1)
        let first = await http.urls().first
        let request = try XCTUnwrap(URLComponents(url: try XCTUnwrap(first), resolvingAgainstBaseURL: false))
        XCTAssertEqual(request.path, "/v1/feeds/by-name")
        XCTAssertTrue(request.queryItems?.contains(URLQueryItem(name: "include", value: "link_facts")) == true)
        XCTAssertTrue(request.queryItems?.contains(URLQueryItem(name: "agreed_role_other_than", value: "artist")) == true)
        await http.answerAll(body: feeds([("Artist", "artist"), ("Curator", "curator"), ("Studio One", "studio")], next: nil))
        let shown = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertEqual(shown.rows.map(\.name), ["Curator", "Studio One"], "The row with only the role artist is not in Backstage.")
        XCTAssertEqual(shown.rows.map(\.dot), [.curator, .neutral])
        XCTAssertEqual(shown.rows.map(\.target.route), [
            .curator(feedGuid: "Curator", name: "Curator"), .artistPublisher(feedGuid: "Studio One", name: "Studio One"),
        ], "Rainbrook ADR 0050 item 19: a curator row opens the curator page, and each other row opens the artist page.")

        let again = await lists.open(.backstage, baseUrl: base.absoluteString, options: agreedRoleNode, http: http,
                                      filter: filter, scene: SceneActivity(isActive: true))
        XCTAssertTrue(again === runner)
        XCTAssertTrue(lists.runner(for: .backstage) === runner)
        let kept = try await Self.listView(runner) { _ in true }
        XCTAssertEqual(kept.rows.map(\.name), ["Curator", "Studio One"])
        let sent = await http.urls()
        XCTAssertEqual(sent.count, 1, "The second selection sends no request.")

        let other = await lists.open(.artists, baseUrl: base.absoluteString, options: agreedRoleNode, http: http,
                                      filter: filter, scene: SceneActivity(isActive: true))
        let artists = try XCTUnwrap(other)
        XCTAssertFalse(artists === runner)
        await http.waitForCalls(2)
        await http.answerAll(body: names([("Artist", "artist"), ("Studio One", "studio")], next: nil))
        let artistRows = try await Self.listView(artists) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertTrue(artistRows.rows.map(\.name).contains("Artist"))
        let none = await lists.open(.releases, baseUrl: base.absoluteString, options: agreedRoleNode, http: http,
                                      filter: filter, scene: SceneActivity(isActive: true))
        XCTAssertNil(none)
        await runner.send(.closed)
        await artists.send(.closed)
    }

    /// Stophammer ADR 0126 item 14: an agreed role is one role, also when it has a space.
    @MainActor
    func testAnAgreedRoleWithASpaceIsOneRole() async throws {
        let filter = SavedCatalogFilter(defaults: UserDefaults(suiteName: "backstage-\(UUID())")!)
        let http = ControlledSearchHTTP()
        let opened = await ArtistBrowseRunners().open(.backstage, baseUrl: base.absoluteString, options: agreedRoleNode,
                                                      http: http, filter: filter, scene: SceneActivity(isActive: true))
        let runner = try XCTUnwrap(opened)
        await http.waitForCalls(1)
        await http.answerAll(body: feeds([("House", "record label")], next: nil))
        let shown = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertEqual(shown.rows.map { $0.lines.map { RowLineText($0).visible } }, [["Record label · 1 release"]])
        XCTAssertEqual(shown.rows.map(\.dot), [.neutral])
        await runner.send(.closed)
    }

    /// Stophammer ADR 0133: a node that does not list the agreed role filter gets no such field.
    @MainActor
    func testBackstageSendsNoAgreedRoleFilterToANodeThatDoesNotListIt() async throws {
        let filter = SavedCatalogFilter(defaults: UserDefaults(suiteName: "backstage-\(UUID())")!)
        let http = ControlledSearchHTTP()
        let opened = await ArtistBrowseRunners().open(.backstage, baseUrl: base.absoluteString,
                                                      options: nodeOptions(status: 0, body: Data()), http: http, filter: filter,
                                                      scene: SceneActivity(isActive: true))
        let runner = try XCTUnwrap(opened)
        await http.waitForCalls(1)
        let first = await http.urls().first
        let request = try XCTUnwrap(URLComponents(url: try XCTUnwrap(first), resolvingAgainstBaseURL: false))
        XCTAssertEqual(request.path, "/v1/feeds/by-name")
        XCTAssertFalse(request.queryItems?.contains { $0.name == "agreed_role_other_than" } == true)
        await http.failAll()
        await runner.send(.closed)
    }

    /// The current result when only the Backstage request of a search fails, on a node with the agreed role filter
    /// (musicindex-lib api task 078 decision 4). **All** reads the state of each scope, so it shows the failure.
    func testAFailedBackstageRequestShowsItsFailureInAll() throws {
        let list = SearchList(baseUrl: base.absoluteString, options: agreedRoleNode.list)
        XCTAssertTrue(agreedRoleNode.list.searchAgreedRoleOtherThan)
        var requests: [UInt64: String] = [:]
        for effect in list.update(event: .open(text: "studio")) {
            if case .send(let request, let url, _) = effect { requests[request] = url }
        }
        let own = requests.filter { $0.value.contains("agreed_role_other_than=artist") }
        XCTAssertEqual(own.count, 1, "The scope Backstage has its own request.")
        let empty = Data(#"{"data":[],"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"n"}}"#.utf8)
        for (request, url) in requests {
            let fails = url.contains("agreed_role_other_than=artist")
            _ = list.update(event: .response(request: request, status: fails ? 500 : 200, retryAfter: nil,
                                             body: fails ? Data() : empty, nowMs: 0))
        }
        let view = list.view(language: "en")
        for shown in view.scopes where shown.scope != .backstage && shown.scope != .podcasts {
            XCTAssertEqual(shown.state, .idle, "\(shown.scope.title)")
        }
        let backstage = try XCTUnwrap(view.scopes.first { $0.scope == .backstage })
        guard case .failed = backstage.state else { return XCTFail("The scope Backstage gives the list error.") }
        XCTAssertEqual(view.allStates.filter { if case .failed = $0 { true } else { false } }.count, 1,
                       "All shows the failure of the Backstage request.")
    }

    /// **Try Again** of an artist list sends `open`. The crate then sends the failed request again.
    func testTryAgainSendsTheFailedRequestOfBackstageAgain() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: ArtistBrowseList.backstage(baseUrl: base.absoluteString, options: Self.sortOptions), http: http)
        await runner.send(.open)
        await http.waitForCalls(1)
        await http.failAll()
        _ = try await Self.listView(runner) { if case .failed = $0.state { true } else { false } }
        await runner.send(.open)
        await http.waitForCalls(3)
        let urls = await http.urls()
        XCTAssertEqual(urls.count, 3)
        XCTAssertEqual(urls.first, urls.last)
        await http.answerAll(body: feeds([("Studio One", "studio")], next: nil))
        let shown = try await Self.listView(runner) { $0.state == .idle }
        XCTAssertEqual(shown.rows.map(\.name), ["Studio One"])
        await runner.send(.closed)
    }

    /// **Try Again** of **Releases** and **Podcasts** sends `open` with the query of the tab.
    func testTryAgainSendsTheFailedRequestOfTheNewestFeedsAgain() async throws {
        for query in [SearchBrowse.releasesQuery(for: .all), SearchBrowse.podcastsQuery] {
            let http = ControlledSearchHTTP()
            let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
            await runner.send(.open(query: query))
            await http.waitForCalls(1)
            await http.failAll()
            _ = try await Self.listView(runner) { if case .failed = $0.state { true } else { false } }
            await runner.send(.open(query: query))
            await http.waitForCalls(3)
            let urls = await http.urls()
            XCTAssertEqual(urls.count, 3)
            XCTAssertEqual(urls.first, urls.last)
            await http.answerAll(body: recentPage(["one"], next: nil))
            let shown = try await Self.listView(runner) { $0.state == .idle }
            XCTAssertEqual(shown.rows.count, 1)
            await runner.send(.closed)
        }
    }

    func testTryAgainSendsTheFailedRequestOfTheNewestTracksAgain() async throws {
        let http = ControlledSearchHTTP()
        let runner = ListRunner(list: RecentTracksList(baseUrl: base.absoluteString), http: http)
        await runner.send(.open)
        await http.waitForCalls(1)
        await http.failAll()
        _ = try await Self.listView(runner) { if case .failed = $0.state { true } else { false } }
        await runner.send(.open)
        await http.waitForCalls(3)
        let urls = await http.urls()
        XCTAssertEqual(urls.count, 3)
        XCTAssertEqual(urls.first, urls.last)
        await http.answerAll(body: tracksPage(["one"], next: nil))
        let shown = try await Self.listView(runner) { $0.state == .idle }
        XCTAssertEqual(shown.rows.count, 1)
        await runner.send(.closed)
    }

    /// A page that repeats the last row continues at the end that the person saw. After `releaseRows`, the list does
    /// not show, and the same page starts no load.
    func testAListThatDoesNotShowAsksForNoPage() async throws {
        for released in [false, true] {
            let http = ControlledSearchHTTP()
            let runner = ListRunner(list: ArtistBrowseList.backstage(baseUrl: base.absoluteString, options: Self.sortOptions), http: http)
            await runner.send(.open)
            await http.waitForCalls(1)
            await http.answerAll(body: feeds([("Studio One", "studio")], next: "p2"))
            let first = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
            await runner.reachedEnd(of: first)
            await http.waitForCalls(2)
            if released { await runner.releaseRows() }
            await http.answerAll(body: feeds([("Studio One", "studio")], next: "p3"))
            if released {
                let hidden = try await Self.listView(runner) { $0.state == .idle }
                XCTAssertTrue(hidden.hasMore)
                let sent = await http.urls()
                XCTAssertEqual(sent.count, 2, "A list that does not show sends no request for the next page.")
            } else {
                await http.waitForCalls(3)
            }
            await http.failAll()
            await runner.send(.closed)
        }
    }

    /// musicindex ADR 0149: the search of the group podcast keeps the path of the base.
    func testThePodcastSearchKeepsThePathOfTheBase() async throws {
        let base = "https://example.org/mi"
        let http = ControlledSearchHTTP()
        let options = SearchListOptions(plan: options.plan, playlistLinks: true, podcasts: true)
        let search = SearchListRunner(http: http, base: URL(string: base)!, options: options, sleep: { _ in
            throw CancellationError()
        })
        await search.send(.open(text: "title"))
        await http.waitForCalls(4)
        let addresses = await http.urls().map { url in
            url.absoluteString.split(separator: "?", maxSplits: 1).first.map(String.init) ?? ""
        }
        XCTAssertEqual(addresses.count, 4)
        XCTAssertEqual(addresses.filter { $0 == "\(base)/v1/search" }.count, 3)
        XCTAssertEqual(addresses.filter { $0 == "\(base)/podcast/v1/search" }.count, 1)
        await http.failAll()
        await search.send(.closed)
    }
}

extension SearchListRunnerTests {
    /// musicindex ADR 0140 R-LIVETAB-1 items 2 and 3: a segment shows while the node options have no answer.
    @MainActor
    func testLiveSegmentShowsBeforeTheNodeOptionsAnswer() async throws {
        let defaults = UserDefaults(suiteName: "live-tab-model-\(UUID())")!
        let preferences = ListPreferences(defaults: defaults)
        preferences.setLiveSegment(.podcasts)
        let filter = SavedCatalogFilter(defaults: defaults)
        filter.save("-host:wavlake.com")
        let http = ControlledSearchHTTP()
        let client = MusicIndexClient(http: http, base: base, savedFilter: filter, scene: await SceneActivity(isActive: true))
        let model = LiveTabModel(client: client, http: http, base: base, filter: filter, preferences: preferences,
                                 scene: SceneActivity(isActive: true))
        let run = Task { await model.run(feeds: { [] }, stationFeeds: { [] }, received: { _ in }) }
        await http.waitForCalls(1)
        let message = "ADR 0140 R-LIVETAB-1: LiveTabModel.run must show the views before it reads the node options."
        for segment in [LiveSegment.podcasts, .myStations, .music] {
            if segment != .podcasts { await model.select(segment) }
            for _ in 0..<1_000 where model.view.segment != segment { try await Task.sleep(for: .milliseconds(2)) }
            XCTAssertEqual(model.view.segment, segment, message)
        }
        var urls = await http.urls()
        XCTAssertEqual(urls.map(\.absoluteString), [nodeOptionsUrl(baseUrl: base.absoluteString)])

        await http.answerAll(body: Data(#"{"capabilities":[],"list_filters":{"live-items":{"feed":["not_host"]}}}"#.utf8))
        await http.waitForCalls(3)
        urls = await http.urls()
        let music = urls.filter { $0.path == "/v1/live-items" }
        XCTAssertFalse(music.isEmpty)
        for url in music { XCTAssertTrue(url.query?.contains("not_host=wavlake.com") == true, url.absoluteString) }
        XCTAssertEqual(model.view.segment, .music)
        run.cancel()
        await http.failAll()
        await run.value
        await model.runner.send(.closed)
    }
}

extension SearchListRunnerTests {
    /// ADR 0058 item 79: no empty text before the first read ends, or after a failed read.
    @MainActor
    func testLiveEmptyTextShowsOnlyAfterAReadWithNoItem() async throws {
        var answer = try XCTUnwrap(JSONSerialization.jsonObject(with: data("live-items")) as? [String: Any])
        answer["data"] = [Any]()
        let empty = try JSONSerialization.data(withJSONObject: answer)
        for (body, shows) in [(empty, true), (try data("live-items"), false), (nil, false)] {
            let defaults = UserDefaults(suiteName: "live-empty-\(UUID())")!
            let filter = SavedCatalogFilter(defaults: defaults)
            let http = ControlledSearchHTTP()
            let client = MusicIndexClient(http: http, base: base, savedFilter: filter, scene: await SceneActivity(isActive: true))
            let model = LiveTabModel(client: client, http: http, base: base, filter: filter,
                                     preferences: ListPreferences(defaults: defaults),
                                     scene: SceneActivity(isActive: true))
            XCTAssertFalse(LiveTabModel.showsEmptyText(model.view.music))
            var early = false
            let run = Task {
                await model.run(feeds: { [] }, stationFeeds: { [] }, received: {
                    if $0.music.readAtMs == nil, LiveTabModel.showsEmptyText($0.music) { early = true }
                })
            }
            await http.waitForCalls(1)
            await http.answerAll(body: Data(#"{"capabilities":[]}"#.utf8))
            await http.waitForCalls(5)
            if let body { await http.answerAll(body: body) } else { await http.failAll() }
            for _ in 0..<1_000 where model.view.music.readAtMs == nil { try await Task.sleep(for: .milliseconds(2)) }
            XCTAssertNotNil(model.view.music.readAtMs)
            XCTAssertEqual(model.view.music.state == .idle, body != nil)
            XCTAssertEqual(LiveTabModel.showsEmptyText(model.view.music), shows,
                           "ADR 0058 item 79: use the state and readAtMs of the segment.")
            XCTAssertFalse(early, "ADR 0058 item 79: no read ended, so the empty text must not show.")
            run.cancel()
            await run.value
            await model.runner.send(.closed)
        }
    }
}

extension SearchListRunnerTests {
    /// The scene changes while the screen reads the node options. The runner then uses the current state.
    @MainActor
    func testSceneThatBecomesActiveDuringTheWaitSendsTheRequest() async throws {
        let (http, runner) = try await runnerAfterWait(from: false, to: true)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(4)
        await http.failAll()
        await runner.send(.closed)
    }

    @MainActor
    func testSceneThatBecomesInactiveDuringTheWaitSendsNoRequest() async throws {
        let (http, runner) = try await runnerAfterWait(from: true, to: false)
        await runner.send(.open(text: "title"))
        try await Task.sleep(for: .milliseconds(50))
        let paused = await http.urls()
        XCTAssertEqual(paused.map(\.absoluteString), [nodeOptionsUrl(baseUrl: base.absoluteString)])
        // The request goes out at the resume, so the pause was the only reason.
        await runner.send(.appResumed(nowMs: 100))
        await http.waitForCalls(4)
        await http.failAll()
        await runner.send(.closed)
    }

    /// The first open event of a browse list also comes after the state of the scene.
    @MainActor
    func testBrowseListThatOpensInTheBackgroundSendsNoRequest() async throws {
        let http = ControlledSearchHTTP()
        let filter = SavedCatalogFilter(defaults: UserDefaults(suiteName: "scene-\(UUID())")!)
        let opened = await ArtistBrowseRunners().open(.artists, baseUrl: base.absoluteString,
                                                      options: nodeOptions(status: 0, body: Data()), http: http,
                                                      filter: filter, scene: SceneActivity(isActive: false))
        let runner = try XCTUnwrap(opened)
        try await Task.sleep(for: .milliseconds(50))
        let paused = await http.urls()
        XCTAssertTrue(paused.isEmpty)
        await runner.send(.appResumed(nowMs: 100))
        await http.waitForCalls(1)
        await http.failAll()
        await runner.send(.closed)
    }

    /// musicindex ADR 0125 R-VIEW-3 item 3: the page of an artist name follows the scene.
    @MainActor
    func testArtistNamePageSendsItsRequestOnlyWhileTheSceneIsActive() async throws {
        let http = ControlledSearchHTTP()
        let filter = SavedCatalogFilter(defaults: UserDefaults(suiteName: "scene-\(UUID())")!)
        let scene = SceneActivity(isActive: false)
        let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
        await runner.openArtist(key: "the doerfels", filter: filter, scene: scene)
        try await Task.sleep(for: .milliseconds(50))
        let paused = await http.urls()
        XCTAssertTrue(paused.isEmpty)
        scene.isActive = true
        await runner.sendState(of: scene)
        await http.waitForCalls(1)
        let sent = await http.urls()
        XCTAssertEqual(sent.count, 1)
        XCTAssertTrue(sent[0].absoluteString.contains("artist_key=the%20doerfels"), sent[0].absoluteString)
        await http.failAll()
        await runner.send(.closed)
    }

    func testNoTaskOfAScreenReadsTheScenePhaseAfterAWait() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Rainbrook")
        for name in ["SearchView.swift", "SearchFieldPanel.swift", "LiveView.swift"] {
            let text = try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
            XCTAssertFalse(text.contains("if scenePhase"), """
                musicindex ADR 0125 R-VIEW-3 item 3: a task in \(name) keeps the scenePhase value of its start. \
                Call sendState(of: .shared) on the runner.
                """)
        }
    }

    @MainActor
    private func runnerAfterWait(from start: Bool, to end: Bool) async throws -> (ControlledSearchHTTP, SearchListRunner) {
        let http = ControlledSearchHTTP()
        let client = MusicIndexClient(http: http, base: base, scene: await SceneActivity(isActive: true))
        let runner = runner(http)
        let scene = SceneActivity(isActive: start)
        let task = Task { @MainActor in
            _ = await client.openNodeOptions()
            await runner.sendState(of: scene)
        }
        await http.waitForCalls(1)
        scene.isActive = end
        await http.answerAll(body: Data(#"{"capabilities":[]}"#.utf8))
        await task.value
        return (http, runner)
    }
}

extension SearchListRunnerTests {
    @MainActor
    func testSinglesFixtureGivesFilteredGroupsAndArtistCounts() async throws {
        let base = URL(string: UITestLaunchData.indexBase)!
        let filter = SavedCatalogFilter(defaults: UserDefaults(suiteName: "singles-\(UUID())")!)
        let http = UITestIndexHTTP(singles: true)
        let client = MusicIndexClient(http: http, base: base, savedFilter: filter, scene: await SceneActivity(isActive: true))
        _ = await client.openNodeOptions()
        let runner = ListRunner(list: RecentFeedsList(baseUrl: base.absoluteString), http: http)
        await runner.bindFilter(filter)

        await runner.openReleases(.all)
        let all = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertEqual(all.releaseFilters.map(\.filter), [.all, .albumsAndEps, .singles])
        let items = ReleaseListItem.items(in: all)
        guard case .singles(let group)? = items.first else { return XCTFail("The first row has no group.") }
        XCTAssertEqual(group.rows.count, 13)
        XCTAssertEqual(all.rows.first { $0.title == "Inland EP" }?.kind, .ep)

        var mixed = all
        mixed.items = [.release(row: group.rows[0]), .singles(group: group), .release(row: UInt32.max)]
        let mixedItems = ReleaseListItem.items(in: mixed)
        XCTAssertEqual(mixedItems.count, 2)
        XCTAssertNotEqual(mixedItems.first?.id, mixedItems.last?.id)

        let page = await runner.singlesPage(groupId: group.id)
        let opened = try XCTUnwrap(page)
        let missing = await runner.singlesPage(groupId: "missing")
        XCTAssertNil(missing)

        await runner.openReleases(.singles)
        let singles = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertTrue(singles.rows.allSatisfy { $0.kind == .single })
        await runner.openReleases(.albumsAndEps)
        let albums = try await Self.listView(runner) { $0.state == .idle && !$0.rows.isEmpty }
        XCTAssertFalse(albums.rows.contains { $0.kind == .single })
        XCTAssertEqual(Set(albums.rows.map(\.title)), ["Cedar Album", "Harbor Album"])
        await runner.send(.closed)

        let guids = opened.rows.prefix(2).reversed().map(\.feedGuid)
        let loaded = await client.loadArtistReleases(guids, explicitItems: .showAll)
        XCTAssertEqual(loaded.flatMap(\.items).map(\.feedGuid), guids)

        let publisherCount = await client.singlesCount(for: opened.allTarget, filter: filter.filter, explicitItems: .showAll)
        XCTAssertEqual(publisherCount, 14)
        let nameTarget = SearchListRowTarget.artistName(artistKey: UITestSingles.nameKey, name: UITestSingles.nameArtist)
        let nameCount = await client.singlesCount(for: nameTarget, filter: filter.filter, explicitItems: .showAll)
        XCTAssertEqual(nameCount, 3)
        let searchCount = await client.singlesCount(for: .search(query: UITestSingles.artist),
                                                   filter: filter.filter, explicitItems: .showAll)
        XCTAssertNil(searchCount)

        let labelRunner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        let labelPage = try await labelRunner.resolved(kind: .artistPublisher, feedGuid: UITestSingles.labelGUID,
                                                       group: .music, explicitItems: .showAll, client: client)
        XCTAssertEqual(labelPage.works?.sections.map(\.kind), [.albumsAndEps, .singles])
        XCTAssertEqual(labelPage.works?.sections.compactMap(\.count), [1, 1])
        // On 2026-12-25, the header of a label page gave "Artist". Its Backstage row gave "Label".
        let rule = "musicindex ADR 0158 R-AGREED-2: the header of a publisher page gives the agreed roles. "
            + "Use a musicindex-lib revision with publisher_page_word."
        XCTAssertEqual(labelPage.header?.typeWord, "Label", rule)
        XCTAssertEqual(labelPage.header?.metadataLine?.words, "Label · 2 releases", rule)
    }
}
