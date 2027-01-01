import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0149: the scope Podcasts of Search. The crate case files own the requests, the rows, the 404 rule
/// and the page reads. These tests check the parts that the app adds.
final class SearchPodcastsTests: XCTestCase {
    private let empty = Data(#"{"data":[],"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"n"}}"#.utf8)
    private let podcasts = Data(#"""
    {"data":[{"entity_type":"feed","entity_id":"s1","quality_score":95,"rank":-6.1,"title":"Homegrown Hits",
    "release_artist":"DuhLaurien","release_artist_source":"itunes_author","episode_count":164,"medium":"podcast"},
    {"entity_type":"track","entity_id":"e1","quality_score":70,"rank":-7.2,"feed_guid":"s1",
    "href":"/podcast/v1/feeds/s1/tracks/e1","title":"Ho-Ho-Homegrown Hits","feed_title":"Homegrown Hits",
    "pub_date":1694656819,"track_artist":"DuhLaurien"}],
    "pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"n"}}
    """#.utf8)

    private func openList() -> (SearchList, [UInt64: String]) {
        let list = SearchList(baseUrl: "https://node.example", options: SearchListOptions(
            plan: SearchPlanOptions(sendExclusionsOnly: false, searchMedium: false, searchRoleFilter: false),
            playlistLinks: false, podcasts: true))
        var requests: [UInt64: String] = [:]
        for effect in list.update(event: .open(text: "homegrown")) {
            if case .send(let request, let url, _) = effect { requests[request] = url }
        }
        return (list, requests)
    }

    private func answer(_ list: SearchList, _ requests: [UInt64: String], podcastStatus: UInt16) {
        for (request, url) in requests {
            let isPodcast = url.contains("/podcast/v1/")
            _ = list.update(event: .response(request: request, status: isPodcast ? podcastStatus : 200, retryAfter: nil,
                                             body: isPodcast && podcastStatus == 200 ? podcasts : (isPodcast ? Data() : empty),
                                             nowMs: 0))
        }
    }

    func testTheNodeOptionsTurnTheScopeOn() {
        XCTAssertTrue(nodeOptions(status: 0, body: Data()).list.podcasts,
                      "musicindex ADR 0149 R-PODSEARCH-2: the scope shows from the first view, and a 404 keeps it.")
    }

    /// musicindex ADR 0149 R-PODSEARCH-1 item 5: a show and an episode open their page in the group podcast.
    func testAShowAndAnEpisodeOpenTheirPageInTheGroupPodcast() {
        let show = SearchListRowTarget.show(feedGuid: "s1", title: "Homegrown Hits")
        let episode = SearchListRowTarget.episode(feedGuid: "s1", trackGuid: "e1", title: "Ho-Ho-Homegrown Hits")
        XCTAssertEqual(show.route, .podcast(target: show))
        XCTAssertEqual(episode.route, .podcast(target: episode))
        XCTAssertNil(BrowserRoute.podcast(target: show).follow)
        XCTAssertEqual(rowTargetPageOpen(target: show),
                       .open(kind: .release, feedGuid: "s1", trackGuid: nil, group: .podcast))
        XCTAssertEqual(rowTargetPageOpen(target: episode),
                       .open(kind: .release, feedGuid: "s1", trackGuid: "e1", group: .podcast))
        XCTAssertEqual(ListRunner<FeedPage>.refreshEvents(state: .failed(text: "x", failure: .answer), kind: .release, feedGuid: "s1",
                                                          trackGuid: "e1", group: .podcast),
                       [.open(kind: .release, feedGuid: "s1", trackGuid: "e1", group: .podcast)])
    }

    func testThePodcastsScopeFollowsTheMusicScopesAndFillsItsSection() {
        let (list, requests) = openList()
        answer(list, requests, podcastStatus: 200)
        let view = list.view(language: "en")
        XCTAssertEqual(view.scopes.map(\.scope.title), ["Releases", "Tracks", "Artists", "Backstage", "Podcasts"])
        let shown = try? XCTUnwrap(view.scopes.first { $0.scope == .podcasts })
        XCTAssertEqual(shown?.countLabel, "Podcasts, 2 results")
        XCTAssertEqual(view.all.podcasts?.compactMap { typeWord(in: $0.lines) }, ["Show", "Episode"])
        XCTAssertFalse(view.allIsEmpty, "A row in the section Podcasts is a result of All.")
        XCTAssertEqual(view.allStates, Array(repeating: .idle, count: 5))
    }

    func testAPodcastFailureShowsInThePodcastsScopeOnly() {
        let (list, requests) = openList()
        answer(list, requests, podcastStatus: 500)
        let view = list.view(language: "en")
        let shown = view.scopes.first { $0.scope == .podcasts }
        guard case .failed = shown?.state else { return XCTFail("The scope Podcasts gives the list error.") }
        XCTAssertEqual(view.allStates, Array(repeating: .idle, count: 4),
                       "musicindex ADR 0149 R-PODSEARCH-2 item 2: All shows no error for a podcast failure.")
        XCTAssertTrue(view.allIsEmpty)
    }

    /// musicindex ADR 0149 R-PODSEARCH-2: the scope shows from the first view. A 404 keeps it, with the note and no
    /// rows, and All has no section Podcasts.
    func testANodeWithNoPodcastGroupKeepsThePodcastsScopeWithTheNote() {
        let (list, requests) = openList()
        XCTAssertEqual(list.view(language: "en").scopes.map(\.scope.title), ["Releases", "Tracks", "Artists", "Backstage", "Podcasts"])
        answer(list, requests, podcastStatus: 404)
        let view = list.view(language: "en")
        XCTAssertEqual(view.scopes.map(\.scope.title), ["Releases", "Tracks", "Artists", "Backstage", "Podcasts"])
        let shown = view.scopes.first { $0.scope == .podcasts }
        XCTAssertEqual(shown?.state, .idle)
        XCTAssertEqual(shown?.rows, [])
        XCTAssertEqual(shown?.note?.title, "This index has no podcasts.")
        XCTAssertNil(view.all.podcasts)
    }
}

/// The fixed answers of the UI test give the same views as the crate gives for a live node.
final class UITestIndexHTTPTests: XCTestCase {
    private let base = URL(string: UITestLaunchData.indexBase)!

    private func run(_ list: SearchList, _ text: String) async throws -> SearchListView {
        let http = UITestIndexHTTP()
        for effect in list.update(event: .open(text: text)) {
            guard case .send(let request, let url, _) = effect else { continue }
            let answer = try? await http.get(URL(string: url)!)
            let event: SearchListEvent = answer.map {
                .response(request: request, status: UInt16($0.status), retryAfter: nil, body: $0.body, nowMs: 0)
            } ?? .networkFailed(request: request)
            _ = list.update(event: event)
        }
        return list.view(language: "en")
    }

    func testTheTestQueryFindsOneShowAndOneEpisode() async throws {
        let list = SearchList(baseUrl: base.absoluteString, options: nodeOptions(status: 0, body: Data()).list)
        let view = try await run(list, UITestIndexHTTP.podcastQuery)
        XCTAssertEqual(view.all.podcasts?.map(\.title), [UITestIndexHTTP.showTitle, UITestIndexHTTP.episodeTitle])
        XCTAssertEqual(view.all.podcasts?.compactMap { typeWord(in: $0.lines) }, ["Show", "Episode"])
        XCTAssertEqual(view.allStates, Array(repeating: .idle, count: 5))
        let removed = try await run(list, UITestIndexHTTP.noPodcastQuery)
        XCTAssertEqual(removed.scopes.first { $0.scope == .podcasts }?.note?.title, "This index has no podcasts.")
        XCTAssertNil(removed.all.podcasts)
    }

    private func recentShows(_ http: UITestIndexHTTP, group: MediumGroup = .podcast) async throws -> RecentFeedsView {
        let list = RecentFeedsList(baseUrl: base.absoluteString)
        let query = RecentFeedsQuery(artistKey: nil, medium: nil, limit: nil, group: group)
        for effect in list.update(event: .open(query: query)) {
            guard case .send(let request, let url, _) = effect else { continue }
            XCTAssertEqual(URL(string: url)?.path, group == .podcast ? "/podcast/v1/feeds/recent" : "/v1/feeds/recent")
            let answer = try await http.get(URL(string: url)!)
            _ = list.update(event: .response(request: request, status: UInt16(answer.status), retryAfter: nil,
                                             body: answer.body, nowMs: 0))
        }
        return list.view(language: "en")
    }

    /// ADR 0050 items 31 and 32: the browse tab Podcasts lists the test show, and a node with no group podcast gives the note.
    func testTheBrowseTabPodcastsListsTheTestShowOrTheNote() async throws {
        let shows = try await recentShows(UITestIndexHTTP())
        XCTAssertEqual(shows.state, .idle)
        XCTAssertEqual(shows.rows.map(\.feedGuid), [UITestIndexHTTP.showGuid, UITestIndexHTTP.shortShowGuid])
        XCTAssertEqual(shows.rows.map(\.title), [UITestIndexHTTP.showTitle, UITestIndexHTTP.shortShowTitle])
        XCTAssertNil(shows.note)
        let none = try await recentShows(UITestIndexHTTP(noPodcasts: true))
        XCTAssertEqual(none.state, .idle, "R-PODSEARCH-4 item 3: a 404 is not a list error.")
        XCTAssertEqual(none.rows.count, 0)
        XCTAssertEqual(none.note, "This index has no podcasts.")
    }

    /// The UI test of Back in the browse tab Releases needs two rows of tiles, and each tile opens a release page.
    func testTheBrowseTabReleasesListsTheTestReleases() async throws {
        let http = UITestIndexHTTP(browseReleases: true)
        let releases = try await recentShows(http, group: .music)
        XCTAssertEqual(releases.state, .idle)
        XCTAssertEqual(Array(releases.rows.prefix(4).map(\.title)), UITestIndexHTTP.browseReleaseTitles)
        XCTAssertEqual(releases.rows.count, UITestIndexHTTP.browseReleasePageSize)
        XCTAssertTrue(releases.hasMore, "The UI test of the page loads needs more than one page.")
        for row in releases.rows {
            let page = base.appendingPathComponent("v1/feeds/\(row.feedGuid)")
            let answer = UITestIndexHTTP.answer(page, browseReleases: true)
            XCTAssertEqual(answer?.status, 200, "The release \(row.title) has no page.")
        }
    }

    /// musicindex ADR 0180 R-ROWTEXT-4 gives the lines for Browse.
    func testBrowseReleasesHaveATypeAndBrowseShowsDoNot() async throws {
        let releases = try await recentShows(UITestIndexHTTP(browseReleases: true), group: .music)
        XCTAssertFalse(releases.rows.isEmpty)
        for row in releases.rows {
            XCTAssertNotNil(typeWord(in: row.lines), "The release \(row.title) has no type word.")
            XCTAssertNotNil(row.lines.first?.dot)
        }
        let shows = try await recentShows(UITestIndexHTTP())
        XCTAssertFalse(shows.rows.isEmpty)
        for row in shows.rows {
            XCTAssertNil(typeWord(in: row.lines))
            XCTAssertNil(row.lines.first?.dot)
        }
    }

    /// musicindex ADR 0140 R-LIVETAB-1 items 3 and 4: the Live tab has three segments before an answer, and the
    /// fixed 404 gives the note of the segment Podcasts.
    func testTheLiveSegmentPodcastsGivesTheNoteForANodeWithNoPodcasts() async throws {
        let list = LiveTabList(baseUrl: base.absoluteString)
        XCTAssertEqual(list.view(language: "en").segments, [.myStations, .music, .podcasts])
        let runner = ListRunner(list: list, http: UITestIndexHTTP(noPodcasts: true))
        await runner.send(.segment(segment: .podcasts, nowMs: 100, unixSecs: 1_710_299_000))
        await runner.send(.open(feeds: [], nowMs: 100, unixSecs: 1_710_299_000))
        let shown = try await withThrowingTaskGroup(of: LiveTabView.self) { group in
            group.addTask {
                for await view in await runner.views where view.podcasts.note != nil { return view }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(for: .seconds(10))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
        XCTAssertEqual(shown.podcasts.note, "This index has no podcasts.")
        XCTAssertEqual(shown.segment, .podcasts)
        XCTAssertEqual(shown.segments, [.myStations, .music, .podcasts])
    }

    func testTheAppOrderOfTheLiveEventsGivesTheNoteAfterTheSegmentTap() async throws {
        let runner = ListRunner(list: LiveTabList(baseUrl: base.absoluteString), http: UITestIndexHTTP(noPodcasts: true))
        await runner.bindFilter(SavedCatalogFilter())
        await runner.send(.appResumed(nowMs: 100, unixSecs: 1_710_299_000))
        await runner.send(.open(feeds: [], nowMs: 100, unixSecs: 1_710_299_000))
        await runner.send(.stations(feedGuids: []))
        await runner.send(.follows(feeds: [], nowMs: 200, unixSecs: 1_710_299_000))
        await runner.send(.segment(segment: .podcasts, nowMs: 300, unixSecs: 1_710_299_000))
        let shown = try await withThrowingTaskGroup(of: LiveTabView.self) { group in
            group.addTask {
                for await view in await runner.views where view.podcasts.note != nil { return view }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(for: .seconds(10))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
        XCTAssertEqual(shown.podcasts.note, "This index has no podcasts.")
    }

    func testANodeWithNoPodcastsAnswersEachPodcastPathWith404() async throws {
        let http = UITestIndexHTTP(noPodcasts: true)
        for path in ["/podcast/v1/search?q=homegrown", "/podcast/v1/feeds/\(UITestIndexHTTP.showGuid)"] {
            let answer = try await http.get(URL(string: UITestLaunchData.indexBase + path)!)
            XCTAssertEqual(answer.status, 404, path)
        }
        XCTAssertEqual(UITestIndexHTTP.answer(URL(string: UITestLaunchData.indexBase + "/podcast/v1/live-items?view=now")!,
                                              noPodcasts: true)?.status, 404)
        XCTAssertEqual(UITestIndexHTTP.answer(URL(string: UITestLaunchData.indexBase + "/v1/live-items?view=now")!,
                                              noPodcasts: true)?.status, 200)
        XCTAssertNil(UITestIndexHTTP.answer(URL(string: UITestLaunchData.indexBase + "/v1/live-items?view=now")!),
                     "Without the mode, the live items fail as the audit baseline needs.")
    }

    func testTheShowAndTheEpisodePagesOpen() async throws {
        let http = UITestIndexHTTP()
        for target in [SearchListRowTarget.show(feedGuid: UITestIndexHTTP.showGuid, title: UITestIndexHTTP.showTitle),
                       .episode(feedGuid: UITestIndexHTTP.showGuid, trackGuid: UITestIndexHTTP.episodeGuid,
                                title: UITestIndexHTTP.episodeTitle)] {
            let page = FeedPage(baseUrl: base.absoluteString)
            var pending = page.update(event: try XCTUnwrap(rowTargetPageOpen(target: target)))
            while let effect = pending.first {
                pending.removeFirst()
                guard case .send(let request, let url, _) = effect else { continue }
                let answer = try await http.get(URL(string: url)!)
                pending += page.update(event: .response(request: request, status: UInt16(answer.status), retryAfter: nil,
                                                        body: answer.body, nowMs: 0, unixSecs: 0))
            }
            let view = page.view(language: "en")
            XCTAssertEqual(view.state, .idle)
            XCTAssertEqual(view.header?.title, UITestIndexHTTP.showTitle)
            XCTAssertEqual(view.header?.typeWord, "Show")
            XCTAssertEqual(view.rows.map(\.title), [UITestIndexHTTP.episodeTitle])
            XCTAssertEqual(view.footer?.total.hasPrefix("1 episode"), true,
                           "R-PODSEARCH-1 item 6: a podcast page counts episodes, not tracks.")
        }
    }

    func testAnotherRequestFailsAsTheInvalidHostFails() async {
        let http = UITestIndexHTTP()
        for address in ["https://index.invalid/v1/feeds/recent", "https://api.musicindex.org/v1/search?q=homegrown"] {
            do {
                _ = try await http.get(URL(string: address)!)
                XCTFail("\(address) must fail")
            } catch {}
        }
    }
}

private func typeWord(in lines: [RowLine]) -> String? {
    for part in lines.flatMap(\.parts) {
        if case .type(let word) = part { return word }
    }
    return nil
}
