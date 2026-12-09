import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryListsTests: XCTestCase {
    func testTracksKeepReleaseDatesAndNewestOrder() {
        let old = release("old", date: 100)
        let new = release("new", date: 200)
        let contents = LibraryContents(releases: [old, new])
        let rows = LibraryLists.tracks(contents, sort: .newest)
        XCTAssertEqual(rows.map(\.trackGuid), ["new", "old"])
        XCTAssertEqual(rows.map(\.sortDate), [new.releaseDate, old.releaseDate])
        XCTAssertEqual(LibraryLists.releases(contents, sort: .oldest), [old, new])
    }

    func testPublicSortsEachPartAndKeepsCuratorsFirst() {
        let follows = FollowList(follows: [
            Follow(kind: .playlist, key: "p2", name: "Zulu"),
            Follow(kind: .curator, key: "c2", name: "Yankee"),
            Follow(kind: .playlist, key: "p1", name: "Alpha"),
            Follow(kind: .curator, key: "c1", name: "Bravo")
        ])
        XCTAssertEqual(LibraryLists.publicRows(follows, sort: .aToZ).map(\.follow.key), ["c1", "c2", "p1", "p2"])
        XCTAssertEqual(LibraryLists.publicRows(follows, sort: .zToA).map(\.follow.key), ["c2", "c1", "p2", "p1"])
        for sort in [ListSort.newest, .oldest] {
            XCTAssertEqual(LibraryLists.publicRows(follows, sort: sort).map(\.follow.key), ["c2", "c1", "p2", "p1"])
        }
    }

    func testArtistsExcludePublicFollowsAndHaveNoDate() {
        let follows = FollowList(follows: [
            Follow(kind: .artistPublisher, key: "b", name: "Bravo"),
            Follow(kind: .playlist, key: "p", name: "Playlist"),
            Follow(kind: .artistName, key: "a", name: "Alpha")
        ])
        XCTAssertEqual(LibraryLists.artists(LibraryContents(), follows: follows, sort: .aToZ).map(\.title), ["Alpha", "Bravo"])
        XCTAssertEqual(LibraryLists.artists(LibraryContents(), follows: follows, sort: .newest).map(\.title), ["Bravo", "Alpha"])
        XCTAssertTrue(LibraryLists.artists(LibraryContents(), follows: follows, sort: .oldest).allSatisfy { $0.sortDate == nil })
    }

    private func release(_ guid: String, date: TimeInterval) -> LibraryRelease {
        let date = Date(timeIntervalSince1970: date)
        let track = LibraryTrack(
            feedGuid: guid, trackGuid: guid, title: guid, artist: "Artist", releaseTitle: guid,
            typeWord: "Album", releaseDate: date, audioURL: URL(string: "https://example.com/\(guid).mp3")!
        )
        return LibraryRelease(feedGuid: guid, title: guid, artist: "Artist", typeWord: "Album", releaseDate: date, tracks: [track])
    }
}

extension LibraryListsTests {
    private func publisher(_ json: String) throws -> PlaylistPublisherRow {
        try JSONDecoder().decode(PlaylistPublisherRow.self, from: Data(json.utf8))
    }

    private func playlist(
        _ guid: String, title: String, subtitle: String? = nil, date: Int64? = nil,
        confirmed: PublisherLink? = nil, unconfirmed: PublisherLink? = nil
    ) -> RecentFeedRow {
        RecentFeedRow(
            id: guid, feedGuid: guid, title: title, imageUrl: nil, releaseDate: date,
            subtitle: subtitle, subtitleIsFallback: false,
            confirmedPublisher: confirmed, unconfirmedPublisher: unconfirmed
        )
    }

    private func link(_ guid: String, role: String? = nil, agreement: String? = nil) -> PublisherLink {
        PublisherLink(feedGuid: guid, title: nil, role: role, roleAgreement: agreement)
    }

    func testCuratorDetailsPrecedeMissingRouteFollowAndKeepOtherPlaylists() throws {
        let follows = FollowList(follows: [
            Follow(kind: .curator, key: "missing", name: "Alpha"),
            Follow(kind: .curator, key: "c", name: "Saved name"),
            Follow(kind: .playlist, key: "linked", name: "Linked"),
            Follow(kind: .playlist, key: "outside", name: "Outside"),
            Follow(kind: .playlist, key: "unverified", name: "Unverified"),
            Follow(kind: .playlist, key: "plain", name: "Plain"),
            Follow(kind: .playlist, key: "notLoaded", name: "Not loaded")
        ])
        let data = LibraryLists.PublicData(curators: [
            try publisher(#"{"feed_guid":"c","title":"Zulu","agreed_roles":["artist"],"two_way_playlist_link_count":4,"newest_playlist_at":1764720000}"#),
            try publisher(#"{"feed_guid":"notFollowed","title":"Ignore"}"#)
        ], playlists: [
            playlist("linked", title: "Linked", confirmed: link("c", role: "curator", agreement: "both")),
            playlist("outside", title: "Outside", confirmed: link("other")),
            playlist("unverified", title: "Unverified", unconfirmed: link("c")),
            playlist("plain", title: "Plain"),
            playlist("notFollowed", title: "Ignore", confirmed: link("c", role: "label", agreement: "both"))
        ])
        let rows = LibraryLists.publicRows(follows, sort: .aToZ, data: data)
        XCTAssertEqual(rows.map(\.follow.key), ["c", "missing", "notLoaded", "outside", "plain", "unverified"])
        XCTAssertEqual(rows[0].title, "Zulu")
        XCTAssertEqual(rows[0].detail(timeZone: TimeZone(secondsFromGMT: 0)!), "Artist · Curator · 4 playlists · 3 Dec 2025")
        XCTAssertEqual(rows[0].curator?.label.role, .artist)
        XCTAssertEqual(rows[1].detail(), "Following")
        XCTAssertNil(rows[1].curator)
        XCTAssertEqual(rows.last?.detail(), "unverified link")
        let fallback = LibraryLists.publicRows(follows, sort: .aToZ)
        XCTAssertEqual(fallback.map(\.follow.key), ["missing", "c", "linked", "notLoaded", "outside", "plain", "unverified"])
        XCTAssertTrue(fallback.allSatisfy { $0.curator == nil && $0.detail() == "Following" })
    }

    // Operator report, 2026-12-07: the list showed no public playlists when the listener followed nothing.
    func testPublicGivesPublicPlaylistsWithNoFollowsAndKeepsFollowsFirst() throws {
        let data = LibraryLists.PublicData(curators: [
            try publisher(#"{"feed_guid":"c","title":"Curator","agreed_roles":["curator"]}"#)
        ], playlists: [
            playlist("z", title: "Zulu", subtitle: "Someone", date: 100),
            playlist("a", title: "Alpha", date: 200),
            playlist("byCurator", title: "Bravo", confirmed: link("c")),
            playlist("a", title: "Alpha", date: 200)
        ])
        let rows = LibraryLists.publicRows(FollowList(), sort: .aToZ, data: data)
        XCTAssertEqual(rows.map(\.follow.key), ["a", "byCurator", "z"])
        XCTAssertTrue(rows.allSatisfy { !$0.isFollowed && $0.follow.kind == .playlist })
        XCTAssertEqual(rows.last?.detail(), "Someone")
        XCTAssertEqual(rows.first?.detail(), "")
        XCTAssertEqual(LibraryLists.publicRows(FollowList(), sort: .newest, data: data).map(\.follow.key),
                       ["a", "z", "byCurator"])
        let follows = FollowList(follows: [
            Follow(kind: .curator, key: "c", name: "Curator"), Follow(kind: .playlist, key: "z", name: "Zulu")
        ])
        let followed = LibraryLists.publicRows(follows, sort: .aToZ, data: data)
        XCTAssertEqual(followed.map(\.follow.key), ["c", "z", "a"])
        XCTAssertEqual(followed.map(\.isFollowed), [true, true, false])
    }

    func testCuratorSortsUseBindingAndMissingDetailsHaveNoSeparators() throws {
        let follows = FollowList(follows: [
            Follow(kind: .curator, key: "old", name: "Old"),
            Follow(kind: .curator, key: "new", name: "New"),
            Follow(kind: .curator, key: "undated", name: "Undated")
        ])
        let data = LibraryLists.PublicData(curators: [
            try publisher(#"{"feed_guid":"old","title":"Zulu","agreed_roles":["curator"],"newest_playlist_at":100}"#),
            try publisher(#"{"feed_guid":"new","title":"Alpha","agreed_roles":["curator"],"newest_playlist_at":200}"#),
            try publisher(#"{"feed_guid":"undated","title":"Bravo","agreed_roles":["curator"]}"#)
        ], playlists: [])
        for (sort, expected) in [(ListSort.newest, ["new", "old", "undated"]),
                                 (.oldest, ["old", "new", "undated"]),
                                 (.aToZ, ["new", "undated", "old"]), (.zToA, ["old", "undated", "new"])] {
            XCTAssertEqual(LibraryLists.publicRows(follows, sort: sort, data: data).map(\.follow.key), expected)
        }
        let row = LibraryLists.publicRows(follows, sort: .newest, data: data).last!
        XCTAssertEqual(row.detail(), "Curator")
        XCTAssertNil(row.curator?.countText)
        XCTAssertNil(row.curator?.newestPlaylistAt)
        let unknown = LibraryLists.PublicData(curators: [try publisher(#"{"feed_guid":"old","title":"Feed"}"#)], playlists: [])
        let unknownRow = LibraryLists.publicRows(follows, sort: .newest, data: unknown).first!
        XCTAssertNil(unknownRow.curator?.label.role)
        XCTAssertEqual(unknownRow.detail(), "Feed")
    }

    func testPublicDataReadsBothPaginatedRoutesBeforeReturning() async throws {
        let http = FakeMusicIndexHTTP([
            publicAnswer(#"{"capabilities":["playlist_links"]}"#),
            publicAnswer(#"{"data":[{"feed_guid":"c1","title":"One"}],"pagination":{"has_more":true,"cursor":"c2"}}"#),
            publicAnswer(#"{"data":[{"feed_guid":"c2","title":"Two"}],"pagination":{"has_more":false}}"#),
            publicAnswer(#"{"data":[{"feed_guid":"p1","title":"One","feed_url":"https://example.com/p1","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"raw_medium":"musicL"}],"pagination":{"has_more":true,"cursor":"p2"},"meta":{"api_version":"v1","node_pubkey":"test"}}"#),
            publicAnswer(#"{"data":[{"feed_guid":"p2","title":"Two","feed_url":"https://example.com/p2","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"raw_medium":"musicL"}],"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}"#)
        ])
        let loaded = await LibraryLists.PublicData.read(client: MusicIndexClient(http: http), now: 0)
        XCTAssertEqual(loaded?.curators.map(\.feedGuid), ["c1", "c2"])
        XCTAssertEqual(loaded?.playlists.map(\.feedGuid), ["p1", "p2"])
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.map(\.path), ["/v1/node/capabilities", "/v1/feeds/playlist-publishers",
                                        "/v1/feeds/playlist-publishers", "/v1/feeds/recent", "/v1/feeds/recent"])
        XCTAssertTrue(urls.dropFirst().allSatisfy {
            URLComponents(url: $0, resolvingAgainstBaseURL: false)!.queryItems!.contains(URLQueryItem(name: "limit", value: "200"))
        })
    }

    func testPublicDataDisablesDetailsForMissingCapabilityAndFailedReads() async {
        let scenarios: [[FakeMusicIndexHTTP.Answer]] = [
            [publicAnswer(#"{"capabilities":[]}"#)],
            [publicAnswer("", status: 503)],
            [publicAnswer(#"{"capabilities":["playlist_links"]}"#), publicAnswer("", status: 503)],
            [publicAnswer(#"{"capabilities":["playlist_links"]}"#),
             publicAnswer(#"{"data":[],"pagination":{"has_more":false}}"#), publicAnswer("bad JSON")]
        ]
        for answers in scenarios {
            let http = FakeMusicIndexHTTP(answers)
            let loaded = await LibraryLists.PublicData.read(client: MusicIndexClient(http: http), now: 0)
            XCTAssertNil(loaded)
            let calls = await http.callCount()
            XCTAssertEqual(calls, answers.count)
        }
    }

    private func publicAnswer(_ json: String, status: Int = 200) -> FakeMusicIndexHTTP.Answer {
        .init(status: status, retryAfter: nil, body: Data(json.utf8))
    }
}
