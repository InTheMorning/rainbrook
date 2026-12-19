import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0149: the scope Podcasts of Search. The crate case file owns the requests, the rows and the 404
/// rule. These tests check the parts that the app adds.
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

    func testTheAppTurnsTheScopeOffUntilThePodcastPageOpens() {
        let node = SearchListOptions(
            plan: SearchPlanOptions(sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true),
            playlistLinks: true, podcasts: true)
        let options = SearchListRunner.listOptions(node: node)
        XCTAssertFalse(options.podcasts, "musicindex ADR 0149: keep Podcasts off until the crate opens a podcast page.")
        XCTAssertEqual(options.plan, node.plan)
        XCTAssertTrue(options.playlistLinks)
        let list = SearchList(baseUrl: "https://node.example", options: options)
        let urls = list.update(event: .open(text: "homegrown")).compactMap { effect -> String? in
            if case .send(_, let url, _) = effect { url } else { nil }
        }
        XCTAssertFalse(urls.contains { $0.contains("/podcast/v1/") })
        XCTAssertFalse(list.view().scopes.contains { $0.scope == .podcasts })
        XCTAssertNil(list.view().all.podcasts)
    }

    func testThePodcastsScopeFollowsTheMusicScopesAndFillsItsSection() {
        let (list, requests) = openList()
        answer(list, requests, podcastStatus: 200)
        let view = list.view()
        XCTAssertEqual(view.scopes.map(\.scope.title), ["Releases", "Tracks", "Artists", "Labels", "Podcasts"])
        let shown = try? XCTUnwrap(view.scopes.first { $0.scope == .podcasts })
        XCTAssertEqual(shown?.countLabel, "Podcasts, 2 results")
        XCTAssertEqual(view.all.podcasts?.map(\.typeWord), ["Show", "Episode"])
        XCTAssertFalse(view.allIsEmpty, "A row in the section Podcasts is a result of All.")
        XCTAssertEqual(view.allStates, Array(repeating: .idle, count: 5))
    }

    func testAPodcastFailureShowsInThePodcastsScopeOnly() {
        let (list, requests) = openList()
        answer(list, requests, podcastStatus: 500)
        let view = list.view()
        let shown = view.scopes.first { $0.scope == .podcasts }
        guard case .failed = shown?.state else { return XCTFail("The scope Podcasts gives the list error.") }
        XCTAssertEqual(view.allStates, Array(repeating: .idle, count: 4),
                       "musicindex ADR 0149 R-PODSEARCH-2 item 2: All shows no error for a podcast failure.")
        XCTAssertTrue(view.allIsEmpty)
    }

    func testANodeWithNoPodcastGroupHasNoPodcastsScope() {
        let (list, requests) = openList()
        answer(list, requests, podcastStatus: 404)
        let view = list.view()
        XCTAssertEqual(view.scopes.map(\.scope.title), ["Releases", "Tracks", "Artists", "Labels"])
        XCTAssertNil(view.all.podcasts)
        XCTAssertEqual(view.allStates, Array(repeating: .idle, count: 4))
    }
}
