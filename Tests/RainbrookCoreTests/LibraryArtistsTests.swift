import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryArtistsTests: XCTestCase {
    private func inputs(_ artist: String? = "Band", publishers: [[String: Any]] = []) throws -> LibraryArtistInputs {
        let feed = try JSONDecoder().decode(FeedResponse.self, from: JSONSerialization.data(withJSONObject: [
            "feed_guid": "r", "title": "Release", "release_artist": artist as Any? ?? NSNull(),
            "release_artist_source": "itunes_author", "publisher": publishers
        ]))
        return LibraryArtistInputs(release: FeedPageRelease(
            feedGuid: "r", title: "Release", releaseDate: nil, imageUrl: nil, releaseKind: nil, trackCount: 0,
            typeWord: nil, releaseArtist: feed.releaseArtist, releaseArtistSource: feed.releaseArtistSource,
            publishers: (feed.publisher ?? []).compactMap(\.releaseLink)))
    }

    private func release(_ guid: String, inputs: LibraryArtistInputs?, date: Double? = nil) -> LibraryRelease {
        LibraryRelease(feedGuid: guid, title: guid, artist: "Track artist", typeWord: "Album",
                       releaseDate: date.map(Date.init(timeIntervalSince1970:)), tracks: [], artistInputs: inputs)
    }

    private func facts(_ guid: String, role: String? = nil) throws -> PublisherFactsRow {
        try JSONDecoder().decode(PublisherFactsRow.self, from: JSONSerialization.data(withJSONObject: [
            "feed_guid": guid, "title": guid, "two_way_link_count": 1,
            "agreed_roles": role.map { [$0] } ?? [], "confirmed_release_artists": [guid]
        ]))
    }

    private func link(_ guid: String, role: String? = nil) -> [String: Any] {
        ["publisher_feed_guid": guid, "remote_feed_title": guid, "direction": "music_to_publisher",
         "two_way_validated": true, "role_agreement": role == nil ? "none" : "both",
         "publisher_rel": role as Any? ?? NSNull(), "music_rel": role as Any? ?? NSNull(),
         "music_names_publisher": false]
    }

    // ADR 0044 items 5 and 13, operator finding 3 of 2026-12-07: one list with no group, and each row keeps its dot.
    func testReleaseBelongsToEachArtistInOneListAndRowsKeepTheirDot() throws {
        let inputs = try inputs("Inferred", publishers: [link("Inferred"), link("Stated", role: "artist")])
        let contents = LibraryContents(releases: [release("r", inputs: inputs)])
        let data = LibraryArtists.Data(publishers: [try facts("Inferred"), try facts("Stated", role: "artist")],
                                      playlistLinks: false)
        let rows = LibraryLists.artists(contents, follows: FollowList(), sort: .aToZ, data: data)
        XCTAssertEqual(rows.map(\.title), ["Inferred", "Stated"])
        XCTAssertEqual(rows.map(\.kind), [.inferred, .stated])
        XCTAssertEqual(rows.map(\.hollowDot), [true, false])
        XCTAssertEqual(rows.map(\.detail), ["1 release", "1 release"])
        XCTAssertTrue(LibraryArtists.needsFacts(contents, follows: FollowList()))
    }

    func testNameFollowJoinsCreditAndDifferentFeedGuidsGiveReleaseCount() throws {
        let input = try inputs("Band")
        guard case .name(let key, _) = input.artistRow else { return XCTFail("Expected a name row.") }
        let follows = FollowList(follows: [Follow(kind: .artistName, key: key, name: "Saved name"),
                                           Follow(kind: .artistName, key: "alone", name: "Alone"),
                                           Follow(kind: .curator, key: "ignore", name: "Ignore")])
        let contents = LibraryContents(releases: [release("r", inputs: input)])
        let data = LibraryArtists.Data(publishers: [], playlistLinks: false)
        let rows = LibraryLists.artists(contents, follows: follows, sort: .aToZ, data: data)
        XCTAssertEqual(rows.map(\.kind), [.names, .names])
        XCTAssertEqual(rows.map(\.title), ["Alone", "Band"])
        XCTAssertEqual(rows.map(\.detail), ["Following", "1 release"])
        XCTAssertFalse(rows[0].canSelect)
        XCTAssertFalse(LibraryArtists.needsFacts(contents, follows: follows))
        let two = LibraryContents(releases: [release("r", inputs: input), release("s", inputs: input)])
        XCTAssertEqual(LibraryArtists.rows(two, follows: FollowList(), sort: .aToZ)[0].detail, "2 releases")
        XCTAssertEqual(ActionMessageText.count(1, unit: .artist), "1 artist")
        XCTAssertEqual(ActionMessageText.count(2, unit: .artist), "2 artists")
    }

    func testMissingFactsOtherArtistsAndNoArtistIsLast() throws {
        let input = try inputs(publishers: [link("Missing", role: "artist")])
        let contents = LibraryContents(releases: [release("r", inputs: input),
                                                release("none", inputs: try inputs(nil)),
                                                release("unread", inputs: nil)])
        let data = LibraryArtists.Data(publishers: [], playlistLinks: false)
        for sort in [ListSort.aToZ, .zToA] {
            let rows = LibraryArtists.rows(contents, follows: FollowList(), sort: sort, data: data)
            XCTAssertEqual(rows.map(\.kind), [.other, .noArtist])
            XCTAssertEqual(rows.map(\.title), ["Missing", "Unknown artist"])
            XCTAssertNil(rows[1].route)
            XCTAssertTrue(rows[1].canSelect)
            XCTAssertEqual(rows.map(\.hollowDot), [false, false])
        }
        XCTAssertEqual(LibraryArtists.rows(contents, follows: FollowList(), sort: .aToZ).map(\.kind), [.other, .noArtist])
        let nilGroup = LibraryArtists.Data(publishers: [try facts("Missing", role: "label")], playlistLinks: false)
        XCTAssertEqual(LibraryArtists.rows(contents, follows: FollowList(), sort: .aToZ, data: nilGroup)[0].kind, .other)
    }

    func testNewestReleaseDateSortsInEachDirectionAndUndatedFollowIsLast() throws {
        let contents = LibraryContents(releases: [release("r1", inputs: try inputs("Old"), date: 100),
                                                release("r2", inputs: try inputs("New"), date: 200),
                                                release("r3", inputs: try inputs("Old"), date: 150)])
        let follows = FollowList(follows: [Follow(kind: .artistName, key: "alone", name: "Alone")])
        for (sort, titles) in [(ListSort.newest, ["New", "Old", "Alone"]), (.oldest, ["Old", "New", "Alone"])] {
            let rows = LibraryArtists.rows(contents, follows: follows, sort: sort)
            XCTAssertEqual(rows.map(\.title), titles)
            XCTAssertEqual(rows.first { $0.title == "Old" }?.sortDate, Date(timeIntervalSince1970: 150))
        }
    }

    func testSelectionIncludesEachReleaseAndSingleTrackOfTheRow() throws {
        let input = try inputs("Band")
        let track = LibraryTrack(feedGuid: "r", trackGuid: "t", title: "Track", artist: "Different artist",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!,
                                 artistInputs: input)
        let contents = LibraryContents(releases: [release("r", inputs: input), release("s", inputs: input),
                                                release("other", inputs: try inputs("Other"))], singleTracks: [track])
        let row = try XCTUnwrap(LibraryArtists.rows(contents, follows: FollowList(), sort: .aToZ).first)
        XCTAssertEqual(row.detail, "2 releases")
        XCTAssertEqual(row.items(in: contents).releases.map(\.feedGuid), ["r", "s"])
        XCTAssertEqual(row.items(in: contents).singleTracks, [track])
    }

    func testFeedGuidUsesOneArtistInputAndTheNewestItemDate() throws {
        let input = try inputs("Band")
        let track = LibraryTrack(feedGuid: "r", trackGuid: "t", title: "Track", artist: "Track artist",
                                 releaseTitle: "Release", typeWord: "Album", releaseDate: Date(timeIntervalSince1970: 200),
                                 audioURL: URL(string: "https://example.org/t")!, artistInputs: try inputs("Old credit"))
        let contents = LibraryContents(releases: [release("r", inputs: input, date: 100)], singleTracks: [track])
        let rows = LibraryArtists.rows(contents, follows: FollowList(), sort: .aToZ)
        XCTAssertEqual(rows.map(\.title), ["Band"])
        XCTAssertEqual(rows[0].sortDate, Date(timeIntervalSince1970: 200))
        XCTAssertEqual(rows[0].detail, "1 release")
    }

    func testPublisherTitlePrefersFactsThenLinkThenFollowThenGuid() throws {
        let contents = LibraryContents(releases: [release("r", inputs: try inputs(publishers: [link("Linked", role: "artist")]))])
        let follows = FollowList(follows: [Follow(kind: .artistPublisher, key: "Linked", name: "Saved"),
                                           Follow(kind: .artistPublisher, key: "follow", name: "Follow title")])
        let plain = LibraryArtists.rows(contents, follows: follows, sort: .aToZ)
        XCTAssertEqual(plain.map(\.title), ["Follow title", "Linked"])
        let fact = try JSONDecoder().decode(PublisherFactsRow.self, from: Data(#"{"feed_guid":"Linked","title":"API title"}"#.utf8))
        let withFacts = LibraryArtists.rows(contents, follows: follows, sort: .aToZ,
                                            data: .init(publishers: [fact], playlistLinks: false))
        XCTAssertEqual(withFacts.map(\.title), ["API title", "Follow title"])
        let missingTitle = try inputs(publishers: [["publisher_feed_guid": "guid", "direction": "music_to_publisher",
                                                  "two_way_validated": true, "role_agreement": "both",
                                                  "publisher_rel": "artist", "music_rel": "artist"]])
        let missing = LibraryContents(releases: [release("r", inputs: missingTitle)])
        XCTAssertEqual(LibraryArtists.rows(missing, follows: FollowList(), sort: .aToZ)[0].title, "guid")
    }

    func testMissingInputGuidsAreUniqueAndHydrationPreservesCurrentItems() throws {
        let track = LibraryTrack(feedGuid: "r", trackGuid: "t", title: "Track", artist: "Artist",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        var contents = LibraryContents(releases: [release("r", inputs: nil)], singleTracks: [track])
        XCTAssertEqual(LibraryArtists.missingFeedGuids(contents), ["r"])
        let input = try inputs()
        contents.setArtistInputs(input, feedGuid: "r")
        XCTAssertEqual(contents.releases[0].artistInputs, input)
        XCTAssertEqual(contents.singleTracks[0].artistInputs, input)
        XCTAssertTrue(LibraryArtists.missingFeedGuids(contents).isEmpty)
        contents.setArtistInputs(input, feedGuid: "removed")
        XCTAssertEqual(contents.releases.count, 1)
    }

    func testFactsReadUsesPaginationCacheExpiryAndRefresh() async throws {
        let capabilities = #"{"capabilities":["playlist_links"],"include_params":{"feed_list":["link_facts"]}}"#
        let first = #"{"data":[{"feed_guid":"a","title":"A"}],"pagination":{"has_more":true,"cursor":"next"}}"#
        let last = #"{"data":[{"feed_guid":"b","title":"B"}],"pagination":{"has_more":false}}"#
        let http = FakeMusicIndexHTTP([capabilities, first, last, capabilities, last, capabilities, last].map(answer))
        let client = MusicIndexClient(http: http)
        let cache = LibraryArtistData()
        let initial = await cache.read(client: client, now: 0)
        XCTAssertEqual(initial?.publishers.map(\.feedGuid), ["a", "b"])
        XCTAssertEqual(initial?.playlistLinks, true)
        _ = await cache.read(client: client, now: 3599)
        var calls = await http.callCount()
        XCTAssertEqual(calls, 3)
        _ = await cache.read(client: client, now: 3600)
        _ = await cache.read(client: client, now: 3601, refresh: true)
        calls = await http.callCount()
        XCTAssertEqual(calls, 7)
        let urls = await http.requestedURLs()
        XCTAssertEqual(URLComponents(url: urls[2], resolvingAgainstBaseURL: false)?.queryItems?.last,
                       URLQueryItem(name: "cursor", value: "next"))
    }

    func testFactsReadFailureAndAbsentCapabilityGiveNoFacts() async {
        for answers in [
            [answer(#"{"capabilities":["link_facts"]}"#)],
            [answer(#"{"capabilities":[],"include_params":{"feed_list":["link_facts"]}}"#),
             FakeMusicIndexHTTP.Answer(status: 503, retryAfter: nil, body: Data())]
        ] {
            let http = FakeMusicIndexHTTP(answers)
            let data = await LibraryArtists.Data.read(client: MusicIndexClient(http: http), now: 0)
            XCTAssertNil(data)
            let calls = await http.callCount()
            XCTAssertEqual(calls, answers.count)
        }
    }

    private func answer(_ json: String) -> FakeMusicIndexHTTP.Answer {
        .init(status: 200, retryAfter: nil, body: Data(json.utf8))
    }
}
