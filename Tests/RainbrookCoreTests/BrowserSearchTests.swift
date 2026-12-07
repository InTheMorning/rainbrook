import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class BrowserSearchTests: XCTestCase {
    private let options = SearchPlanOptions(
        sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true
    )

    private func answer(
        _ rows: [[String: Any]] = [], more: Bool = false, status: Int = 200
    ) throws -> FakeMusicIndexHTTP.Answer {
        .init(status: status, retryAfter: nil, body: try JSONSerialization.data(withJSONObject: [
            "data": rows, "pagination": ["cursor": more ? "next" as Any : NSNull(), "has_more": more]
        ]))
    }

    private func hit(_ index: Int, type: String = "feed", roles: [String] = []) -> [String: Any] {
        ["entity_type": type, "entity_id": "id-\(index)", "title": "Title \(index)",
         "feed_guid": "release", "feed_title": "Release title", "track_artist": "Track artist",
         "agreed_roles": roles, "pub_date": index]
    }

    /// A `publisher` row with the link facts of `include=link_facts` (Stophammer ADR 0076 §3).
    private func publisher(_ index: Int, roles: [String] = []) -> [String: Any] {
        var row = hit(index, type: "publisher", roles: roles)
        row["two_way_link_count"] = 1
        return row
    }

    private func assertRequests(_ text: String, options: SearchPlanOptions) async throws {
        let plan = searchPlan(text: text, options: options)
        let http = FakeMusicIndexHTTP(try (0..<3).map { _ in try answer() })
        var search = BrowserSearch()
        await search.search(text, options: options, client: MusicIndexClient(http: http), now: 0)
        let urls = await http.requestedURLs()
        switch plan {
        case let .send(feed, track, publisher):
            let requests = [("feed", feed), ("track", track), ("publisher", publisher)]
                .compactMap { type, request in request.map { (type, $0) } }
            XCTAssertEqual(urls.count, requests.count)
            for (url, pair) in zip(urls, requests) {
                XCTAssertEqual(url.path, "/v1/search")
                var expected = [URLQueryItem(name: "type", value: pair.0)]
                if let q = pair.1.q { expected.append(URLQueryItem(name: "q", value: q)) }
                expected += pair.1.params.map { URLQueryItem(name: $0.name, value: $0.value) }
                if pair.0 == "publisher" { expected.append(URLQueryItem(name: "include", value: "link_facts")) }
                XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems, expected)
            }
        case .skip:
            XCTAssertTrue(urls.isEmpty)
            for scope in BrowserSearch.Scope.allCases {
                XCTAssertEqual(search.notes[scope], searchNote(text: text, options: options, library: .absent))
            }
        }
        XCTAssertEqual(search.plan, plan)
    }

    func testRequestsFollowBindingPlan() async throws {
        try await assertRequests(#"artist:"mira quell" kind:single"#, options: options)
        try await assertRequests(#"-host:"wavlake.com""#, options: options)
        try await assertRequests(#"-host:"wavlake.com""#, options: SearchPlanOptions(
            sendExclusionsOnly: false, searchMedium: false, searchRoleFilter: false
        ))
        try await assertRequests("duration:>3m", options: options)
    }

    func testScopesAndRoleCountsUseOnePage() async throws {
        let publishers = [publisher(0, roles: ["artist"]), publisher(1, roles: ["label"]),
                          publisher(2, roles: ["curator"]), publisher(3)]
        let http = FakeMusicIndexHTTP([
            try answer((0..<20).map { hit($0) }),
            try answer((0..<20).map { hit($0, type: "track") }, more: true),
            try answer(publishers, more: true)
        ])
        var search = BrowserSearch()
        XCTAssertNil(search.countText(scope: .releases))
        XCTAssertEqual(search.countLabel(scope: .releases), "Releases")
        await search.search("title", options: options, client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(BrowserSearch.Scope.allCases.map(\.title), ["All", "Releases", "Tracks", "Artists", "Labels"])
        XCTAssertEqual(search.countText(scope: .releases), "20")
        XCTAssertEqual(search.countText(scope: .tracks), "20+")
        XCTAssertNil(search.countText(scope: .all))
        XCTAssertEqual(search.countLabel(scope: .tracks), "Tracks, 20 or more results")
        XCTAssertEqual(search.countLabel(scope: .releases), "Releases, 20 results")
        XCTAssertEqual(search.shown(.artists).map(\.title), ["Title 0"])
        XCTAssertEqual(search.shown(.labels).map(\.title), ["Title 1"])
        XCTAssertEqual(search.countText(scope: .artists), "1+")
        // musicindex ADR 0122 R-CLIENT-4 item 3: the words come from the link facts, not from the scope.
        XCTAssertEqual(search.shown(.all).suffix(4).map(\.typeWord), ["Artist", "Label", "Curator", "Feed"])
        XCTAssertEqual(search.shown(.all).suffix(4).map(\.dot), [.artist, .label, .curator, .feed])
        XCTAssertEqual(search.shown(.all).suffix(4).map(\.hollowDot), [false, false, false, true])
        XCTAssertEqual(search.shown(.all).suffix(4).map(\.route), [
            .artistPublisher(feedGuid: "id-0", name: "Title 0"), .artistPublisher(feedGuid: "id-1", name: "Title 1"),
            .curator(feedGuid: "id-2", name: "Title 2"), .artistPublisher(feedGuid: "id-3", name: "Title 3")
        ])
        XCTAssertEqual(search.shown(.all).count, 14)
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.count, 3)
        XCTAssertFalse(urls.contains { $0.path == "/v1/live-items" })
    }

    /// ADR 0042: with `search_role_filter`, "role:curator" sends `role=curator`. Without it, no request sends `role`.
    func testRoleQueryFollowsTheCapability() async throws {
        for enabled in [true, false] {
            let http = FakeMusicIndexHTTP(Array(repeating: try answer(), count: 6))
            var search = BrowserSearch()
            let options = SearchPlanOptions(sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: enabled)
            await search.search("role:curator", options: options, client: MusicIndexClient(http: http), now: 0)
            let roles = await http.requestedURLs().flatMap {
                URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems ?? []
            }.filter { $0.name == "role" }.map(\.value)
            XCTAssertEqual(roles.isEmpty, !enabled)
            XCTAssertTrue(roles.allSatisfy { $0 == "curator" })
        }
    }

    func testEmptyRolePageWithMoreHasNoCount() async throws {
        let http = FakeMusicIndexHTTP([
            try answer(), try answer(), try answer([publisher(0, roles: ["curator"])], more: true)
        ])
        var search = BrowserSearch()
        await search.search("Artist live", options: options, client: MusicIndexClient(http: http), now: 0)
        XCTAssertNil(search.countText(scope: .artists))
        XCTAssertNil(search.countText(scope: .labels))
        XCTAssertEqual(search.countText(scope: .tracks), "0")
        XCTAssertTrue(search.shown(.all).allSatisfy { $0.typeWord == "Curator" })
        let urls = await http.requestedURLs()
        XCTAssertTrue(urls.allSatisfy { $0.path == "/v1/search" })
    }

    func testFailureKeepsEarlierRowsAndClearsCount() async throws {
        let http = FakeMusicIndexHTTP([
            try answer([hit(0)]), try answer(), try answer(),
            try answer(status: 503), try answer(), try answer(),
            try answer([hit(1)]), try answer(), try answer()
        ])
        let client = MusicIndexClient(http: http)
        var search = BrowserSearch()
        await search.search("one", options: options, client: client, now: 0)
        let earlier = search.shown(.releases)
        await search.search("two", options: options, client: client, now: 1)
        XCTAssertTrue(search.isUnavailable)
        XCTAssertEqual(search.shown(.releases), earlier)
        XCTAssertNil(search.countText(scope: .releases))
        await search.search("two", options: options, client: client, now: 2)
        XCTAssertFalse(search.isUnavailable)
        XCTAssertEqual(search.shown(.releases).first?.title, "Title 1")
        await search.search("", options: options, client: client, now: 3)
        XCTAssertTrue(search.shown(.all).isEmpty)
        XCTAssertNil(search.countText(scope: .releases))
        let calls = await http.callCount()
        XCTAssertEqual(calls, 9)
    }

    func testScopeNoteAndNoRequestCount() async throws {
        let text = "kind:single"
        let http = FakeMusicIndexHTTP([try answer(), try answer()])
        var search = BrowserSearch()
        await search.search(text, options: options, client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(search.notes[.artists], scopeNote(text: text, options: options, entity: .publisher))
        XCTAssertEqual(search.notes[.labels], search.notes[.artists])
        XCTAssertNil(search.countText(scope: .artists))
    }

    func testListSortsAndReleaseTypeWords() async throws {
        var playlist = hit(0)
        playlist["medium"] = "musicL"
        let http = FakeMusicIndexHTTP([try answer([hit(2), playlist, hit(1)]), try answer(), try answer()])
        var search = BrowserSearch()
        await search.search("title", options: options, client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(search.sort, .relevance)
        XCTAssertEqual(search.shown(.releases).map(\.title), ["Title 2", "Title 0", "Title 1"])
        for (sort, expected) in [(BrowserSearch.Sort.aToZ, [0, 1, 2]), (.zToA, [2, 1, 0]),
                                 (.newest, [2, 1, 0]), (.oldest, [0, 1, 2])] {
            search.sort = sort
            XCTAssertEqual(search.shown(.releases).map(\.title), expected.map { "Title \($0)" })
        }
        XCTAssertEqual(search.shown(.releases).first?.typeWord, "Playlist")
        XCTAssertEqual(search.shown(.releases).first?.route, .playlist(feedGuid: "id-0", title: "Title 0"))
        // musicindex ADR 0080 R-WORD-1 item 7: a music feed with no stated kind and no count has no type word.
        XCTAssertEqual(search.shown(.releases).dropFirst().map(\.typeWord), [nil, nil])
        XCTAssertEqual(["album", "ep", "single", "unknown"].map { ReleaseTypeWord.word(releaseKind: $0) },
                       ["Album", "EP", "Single", "Release"])
        XCTAssertEqual(ReleaseTypeWord.word(releaseKind: nil), "Release")
    }

    /// musicindex ADR 0122 R-CLIENT-4 item 3: a publisher row with no link facts gives "Feed" with a ring.
    func testPublisherRowWithNoLinkFactsIsAFeed() async throws {
        let http = FakeMusicIndexHTTP([
            try answer(), try answer(), try answer([hit(0, type: "publisher", roles: ["artist"])])
        ])
        var search = BrowserSearch()
        await search.search("title", options: options, client: MusicIndexClient(http: http), now: 0)
        let row = try XCTUnwrap(search.shown(.artists).first)
        XCTAssertEqual(row.typeWord, "Feed")
        XCTAssertEqual(row.dot, .feed)
        XCTAssertTrue(row.hollowDot)
    }

    /// musicindex ADR 0122 R-CLIENT-3: the credit line of a track row and of a release row.
    func testCreditLinesFollowTheBinding() async throws {
        var noArtist = hit(0, type: "track")
        noArtist["track_artist"] = NSNull()
        noArtist["release_artist"] = "Release artist"
        var placeholder = hit(1)
        placeholder["release_artist"] = "Feed owner"
        placeholder["release_artist_source"] = "placeholder"
        var named = hit(2)
        named["release_artist"] = "Release artist"
        let http = FakeMusicIndexHTTP([
            try answer([placeholder, named]), try answer([noArtist, hit(3, type: "track")]), try answer()
        ])
        var search = BrowserSearch()
        await search.search("title", options: options, client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(search.shown(.tracks).map(\.subtitle), ["Unknown artist", "Track artist"])
        XCTAssertEqual(search.shown(.tracks).map(\.subtitleIsFallback), [true, false])
        XCTAssertEqual(search.shown(.releases).map(\.subtitle), ["Unknown artist", "Release artist"])
        XCTAssertEqual(search.shown(.releases).map(\.subtitleIsFallback), [true, false])
    }

    /// ADR 0044 item 51: a track row gives its track GUID and duration, for the Library state and the duration.
    func testTrackRowsGiveTheTrackAndTheDuration() async throws {
        var track = hit(0, type: "track")
        track["duration_secs"] = 235
        let http = FakeMusicIndexHTTP([try answer([hit(1)]), try answer([track]), try answer()])
        var search = BrowserSearch()
        await search.search("title", options: options, client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(search.shown(.tracks).map(\.trackGuid), ["id-0"])
        XCTAssertEqual(search.shown(.tracks).map(\.durationSeconds), [235])
        XCTAssertEqual(search.shown(.releases).map(\.trackGuid), [nil])
        XCTAssertEqual(search.shown(.releases).map(\.durationSeconds), [nil])
    }
}
