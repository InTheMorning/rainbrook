import Foundation
import XCTest
@testable import RainbrookCore

final class BrowserSearchTests: XCTestCase {
    private func answer(_ rows: [[String: Any]], status: Int = 200) throws -> FakeMusicIndexHTTP.Answer {
        let data = try JSONSerialization.data(withJSONObject: [
            "data": rows, "pagination": ["cursor": NSNull(), "has_more": false]
        ])
        return .init(status: status, retryAfter: nil, body: data)
    }

    private func hit(_ index: Int, type: String = "feed", kind: Any = NSNull()) -> [String: Any] {
        ["entity_type": type, "entity_id": "id-\(index)", "title": "Title \(index)",
         "feed_guid": "release", "feed_title": "Release title", "track_artist": "Track artist",
         "release_artist": "Release artist", "release_kind": kind]
    }

    private func liveHit(_ index: Int) -> [String: Any] {
        ["feed_guid": "feed", "live_item_guid": "live-\(index)", "title": "Artist live \(index)",
         "status": "live", "enclosure_url": "https://example.com/live.mp3"]
    }

    func testReleaseTypeWords() {
        XCTAssertEqual(ReleaseTypeWord.word(releaseKind: "album"), "Album")
        XCTAssertEqual(ReleaseTypeWord.word(releaseKind: "ep"), "EP")
        XCTAssertEqual(ReleaseTypeWord.word(releaseKind: "single"), "Single")
        XCTAssertEqual(ReleaseTypeWord.word(releaseKind: nil), "Release")
        XCTAssertEqual(ReleaseTypeWord.word(releaseKind: "other"), "Release")
    }

    func testLiveKindFillsRowsAndKeepsEarlierRowsOnFailure() async throws {
        let http = FakeMusicIndexHTTP([
            try answer([liveHit(0)]), try answer([liveHit(1)]),
            try answer([liveHit(2)]), try answer([], status: 500),
            try answer([liveHit(3)]), try answer([])
        ])
        let client = MusicIndexClient(http: http)
        var search = BrowserSearch()
        await search.search("artist", kind: .live, client: client, now: 0)
        XCTAssertEqual(search.liveRows.map(\.id), ["live-0", "live-1"])
        XCTAssertEqual(search.liveRows.map(\.section), [.liveNow, .startingSoon])
        XCTAssertFalse(search.isUnavailable)
        let earlier = search.liveRows
        await search.search("artist", kind: .live, client: client, now: 1)
        XCTAssertEqual(search.liveRows, earlier)
        XCTAssertTrue(search.isUnavailable)
        await search.search("artist", kind: .live, client: client, now: 2)
        XCTAssertEqual(search.liveRows.map(\.id), ["live-3"])
        XCTAssertFalse(search.isUnavailable)
    }

    func testAllKeepsFirstFiveLiveRowsAndLiveKindKeepsAllRows() async throws {
        let http = FakeMusicIndexHTTP([
            try answer([]), try answer([]), try answer([]), try answer([]), try answer([]),
            try answer((0..<3).map(liveHit)), try answer((3..<8).map(liveHit)),
            try answer((0..<3).map(liveHit)), try answer((3..<8).map(liveHit))
        ])
        let client = MusicIndexClient(http: http)
        var search = BrowserSearch()
        await search.search("artist", kind: .all, client: client, now: 0)
        XCTAssertFalse(search.isUnavailable)
        XCTAssertEqual(search.liveRows.map(\.id), (0..<5).map { "live-\($0)" })
        await search.search("artist", kind: .live, client: client, now: 1)
        XCTAssertEqual(search.liveRows.map(\.id), (0..<8).map { "live-\($0)" })
    }

    func testArtistsFilterPrefixAndKeepBothIdentities() async throws {
        // Stophammer docs/API.md at cf56387: from starts at the order key and keeps the leading article.
        XCTAssertEqual(BrowserSearch.sortKey("The Beatles"), "the beatles")
        XCTAssertEqual(BrowserSearch.sortKey("beatles"), "beatles")
        let http = FakeMusicIndexHTTP([try answer([
            ["kind": "name", "name": "Béatles", "sort_name": "beatles", "key": "béatles"],
            ["kind": "publisher", "name": "Beatles", "sort_name": "beatles", "key": "pub", "feed_guid": "pub"],
            ["kind": "name", "name": "Bee Gees", "sort_name": "bee gees", "key": "bee gees"]
        ])])
        var search = BrowserSearch()
        await search.search("  beat  ", kind: .artists, client: MusicIndexClient(http: http), now: 0)
        let rows = search.shown(.artists)
        XCTAssertEqual(rows.map(\.title), ["Béatles", "Beatles"])
        XCTAssertEqual(rows.map(\.route), [.artistName(key: "béatles", name: "Béatles"), .artistPublisher(feedGuid: "pub", name: "Beatles")])
        XCTAssertEqual(Set(rows.map(\.id)).count, 2)
    }

    func testArtistsReadStopsAtThePageThatEndsAfterThePrefix() async throws {
        // ADR 0037 §Search item 4: the list follows sort_name, so a page that ends after the prefix ends the read.
        func page(_ names: [String], cursor: String) throws -> FakeMusicIndexHTTP.Answer {
            let rows = names.map { ["kind": "name", "name": $0, "sort_name": $0, "key": $0] }
            let data = try JSONSerialization.data(withJSONObject: [
                "data": rows, "pagination": ["cursor": cursor, "has_more": true]
            ])
            return .init(status: 200, retryAfter: nil, body: data)
        }
        let http = FakeMusicIndexHTTP([
            try page(["beat a", "beat b"], cursor: "1"),
            try page(["beat c", "bee gees"], cursor: "2"),
            try page(["bjork"], cursor: "3")
        ])
        var search = BrowserSearch()
        await search.search("beat", kind: .artists, client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(search.shown(.artists).map(\.title), ["beat a", "beat b", "beat c"])
        let calls = await http.callCount()
        XCTAssertEqual(calls, 2, "ADR 0037 §Search item 4: stop the artist read after the prefix. Correct BrowserSearch.artistNames.")
    }

    func testNumericArtistUsesStoredOrderKeyWithoutAnotherGroupPrefix() async throws {
        let http = FakeMusicIndexHTTP([try answer([
            ["kind": "name", "name": "50 Cent", "sort_name": BrowserSearch.sortKey("50 Cent"), "key": "50 cent"]
        ])])
        var search = BrowserSearch()
        await search.search("50", kind: .artists, client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(search.shown(.artists).first?.title, "50 Cent")
    }

    func testAllLimitsEachKindAndKeepsKindSequence() async throws {
        let artists = (0..<7).map {
            ["kind": "name", "name": "Artist \($0)", "sort_name": "artist \($0)", "key": "artist \($0)"]
        }
        let http = FakeMusicIndexHTTP([
            try answer(artists), try answer((0..<7).map { hit($0, kind: "album") }),
            try answer((0..<7).map { hit($0, type: "track") }),
            try answer((0..<7).map { hit($0) }), try answer((0..<7).map { hit($0, type: "publisher") }),
            try answer([]), try answer([])
        ])
        var search = BrowserSearch()
        await search.search("artist", kind: .all, client: MusicIndexClient(http: http), now: 0)
        let expected = BrowserSearch.Kind.allCases.dropFirst().filter { $0 != .live }.flatMap { Array(repeating: $0, count: 5) }
        XCTAssertEqual(search.shown(.all).map(\.kind), expected)
        XCTAssertEqual(search.shown(.tracks).count, 7)
        XCTAssertEqual(search.shown(.tracks).first?.route, .release(feedGuid: "release", title: "Release title"))
        XCTAssertEqual(search.shown(.tracks).first?.subtitle, "Track artist")
        XCTAssertEqual(search.shown(.playlists).first?.route.follow?.kind, .playlist)
        XCTAssertEqual(search.shown(.curators).first?.route.follow?.kind, .curator)
    }

    func testReleaseTypeWords() async throws {
        let kinds: [Any] = ["album", "ep", "single", "unknown", NSNull()]
        let http = FakeMusicIndexHTTP([try answer(kinds.enumerated().map { hit($0.offset, kind: $0.element) })])
        var search = BrowserSearch()
        await search.search("title", kind: .releases, client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(search.shown(.releases).map(\.typeWord), ["Album", "EP", "Single", "Release", "Release"])
    }

    func testFailureKeepsRowsAndGoodReadClearsUnavailable() async throws {
        let http = FakeMusicIndexHTTP([
            try answer([hit(1)]), try answer([], status: 500), try answer([hit(2)])
        ])
        let client = MusicIndexClient(http: http)
        var search = BrowserSearch()
        await search.search("one", kind: .releases, client: client, now: 0)
        let original = search.shown(.releases)
        await search.search("two", kind: .releases, client: client, now: 1)
        XCTAssertTrue(search.isUnavailable)
        XCTAssertEqual(search.shown(.releases), original)
        await search.search("two", kind: .releases, client: client, now: 2)
        XCTAssertFalse(search.isUnavailable)
        XCTAssertEqual(search.shown(.releases).first?.title, "Title 2")
        await search.search(" \n ", kind: .all, client: client, now: 3)
        let calls = await http.callCount()
        XCTAssertEqual(calls, 3)
    }

    func testAllKeepsUnavailableWhenLaterKindsSucceed() async throws {
        let http = FakeMusicIndexHTTP([
            try answer([], status: 503), try answer([hit(1)]), try answer([]), try answer([]), try answer([]),
            try answer([]), try answer([])
        ])
        var search = BrowserSearch()
        await search.search("title", kind: .all, client: MusicIndexClient(http: http), now: 0)
        XCTAssertTrue(search.isUnavailable)
        XCTAssertEqual(search.shown(.all).count, 1)
    }
    func testStophammerADR0090OrderKeyVectors() {
        // Stophammer tests/fixtures/order-key-vectors.json at cf56387 defines these expected keys.
        let vectors: [(String, String)] = [
            ("", ""),
            ("   \t ", ""),
            ("Abbey Road", "abbey road"),
            ("  The   Long\tRoad  ", "the long road"),
            ("ZZ TOP", "zz top"),
            ("Café Tacvba", "cafe tacvba"),
            ("Zëmar Red", "zemar red"),
            ("Zēmar Red", "zemar red"),
            ("À la carte", "a la carte"),
            ("Façade", "facade"),
            ("São Paulo", "sao paulo"),
            ("Ångström", "angstrom"),
            ("Dvořák", "dvorak"),
            ("Øystein Berge", "oystein berge"),
            ("Ægir", "aegir"),
            ("Cœur de pirate", "coeur de pirate"),
            ("Straße", "strasse"),
            ("Łódź", "lodz"),
            ("Đorđe", "dorde"),
            ("Ðana", "dana"),
            ("Þórir", "thorir"),
            ("Işık", "isik"),
            ("ﬁre", "fire"),
            ("ＡＢＣ", "abc"),
            ("Track 2", "track 00000000000000000002"),
            ("Track 10", "track 00000000000000000010"),
            ("1point3", "#00000000000000000001point00000000000000000003"),
            ("007 Agent", "#00000000000000000007 agent"),
            ("12345678901234567890 x", "#12345678901234567890 x"),
            ("123456789012345678901 x", "#123456789012345678901 x"),
            ("$2 Holla", "#$00000000000000000002 holla"),
            ("0$", "#00000000000000000000$"),
            (".Alexander William.", "#.alexander william."),
            ("\"Autumn\" Beat", "#\"autumn\" beat"),
            ("😌 Chill", "#😌 chill"),
            ("Calm 🌊 Waves", "calm 🌊 waves"),
            ("⛧ZBD⛧Chill⛧Vibes⛧", "#⛧zbd⛧chill⛧vibes⛧"),
            ("✳ZBD✳", "#✳zbd✳"),
            ("Ζεν Music", "#ζεν music"),
            ("Кино", "#кино"),
            ("【Ado】うっせぇわ", "#【ado】うっせぇわ"),
            ("ZΞΝ Music", "zξν music"),
            ("Mix²", "mix00000000000000000002"),
            ("#LIII4PRESIDENT", "##liii00000000000000000004president"),
            ("The Beatles", "the beatles"),
        ]
        for (input, expected) in vectors {
            XCTAssertEqual(BrowserSearch.sortKey(input), expected, input)
        }
    }

}
