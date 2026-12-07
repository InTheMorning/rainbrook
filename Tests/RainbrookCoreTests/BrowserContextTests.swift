import Foundation
import XCTest
@testable import RainbrookCore

final class BrowserContextTests: XCTestCase {
    func testAlbumKeepsUnplayableRowsAndContextIndexes() throws {
        // ADR 0037 §The sources of a context items 1 and 3.
        let feed = try decodeFeed(feedJSON(tracks: [("a", "A", 10), ("b", "B", 20), ("c", "C", 30)]))
        let context = BrowserContext(kind: .album, feed: feed, tracks: [
            "album/a": try decodeTrack(trackJSON(feed: "album", guid: "a", enclosure: "https://example.com/a.mp3")),
            "album/b": try decodeTrack(trackJSON(feed: "album", guid: "b", enclosure: nil)),
            "album/c": try decodeTrack(trackJSON(feed: "album", guid: "c", enclosure: "https://example.com/c.mp3"))
        ])

        XCTAssertEqual(context.rows.map(\.title), ["Track a", "Track b", "Track c"])
        XCTAssertEqual(context.rows.map(\.id), [0, 1, 2])
        XCTAssertNil(context.rows[1].item)
        XCTAssertEqual(context.items.count, 2)
        XCTAssertEqual(context.rows[2].contextIndex, 1)
    }

    func testPlaylistSkipsReadWhenTrackGuidIsMissing() async throws {
        // ADR 0037 §The sources of a context item 2.
        let feedBody = feedJSON(remoteItems: [("f", nil, "Missing"), ("f", "t", "Playable")])
        let http = FakeMusicIndexHTTP([
            answer(feedBody), answer(trackJSON(feed: "f", guid: "t", enclosure: "https://example.com/t.mp3"))
        ])
        let context = try await BrowserContext.load(
            kind: .playlist, feedGuid: "playlist", client: MusicIndexClient(http: http), now: 1
        )

        let calls = await http.callCount()
        XCTAssertEqual(calls, 2)
        XCTAssertNil(context.rows[0].item)
        XCTAssertEqual(context.rows[1].item?.trackGuid, "t")
    }

    func testPlaylistWithNoPlayableTrackHasNoItems() async throws {
        // ADR 0037 §The sources of a context item 3.
        let http = FakeMusicIndexHTTP([
            answer(feedJSON(remoteItems: [("f", "t", "Track")])),
            answer(trackJSON(feed: "f", guid: "t", enclosure: nil))
        ])
        let context = try await BrowserContext.load(
            kind: .playlist, feedGuid: "playlist", client: MusicIndexClient(http: http), now: 1
        )

        XCTAssertFalse(context.canPlay)
        XCTAssertTrue(context.items.isEmpty)
    }

    func testFailedTrackReadDoesNotStopLaterRows() async throws {
        // ADR 0037 §The sources of a context item 3.
        let http = FakeMusicIndexHTTP([
            answer(feedJSON(tracks: [("a", "A", nil), ("b", "B", nil)])),
            answer("", status: 500),
            answer(trackJSON(feed: "album", guid: "b", enclosure: "https://example.com/b.mp3"))
        ])
        let context = try await BrowserContext.load(
            kind: .album, feedGuid: "album", client: MusicIndexClient(http: http), now: 1
        )

        XCTAssertNil(context.rows[0].item)
        XCTAssertEqual(context.rows[1].item?.trackGuid, "b")
    }

    func testQueueItemUsesTrackResponseFields() throws {
        // ADR 0037 §The sources of a context item 3.
        let feed = try decodeFeed(feedJSON(tracks: [("uuid", "Feed title", 200)]))
        let track = try decodeTrack(fixture("track"))
        let context = BrowserContext(kind: .album, feed: feed, tracks: ["album/uuid": track])
        let item = try XCTUnwrap(context.rows.first?.item)

        XCTAssertEqual(item.feedGuid, "uuid")
        XCTAssertEqual(item.trackGuid, "uuid")
        XCTAssertEqual(item.title, "Track Title")
        XCTAssertEqual(item.artist, "Artist Name")
        XCTAssertEqual(item.imageURL?.absoluteString, "https://example.com/track.jpg")
        XCTAssertEqual(item.audioURL.absoluteString, "https://example.com/track.mp3")
        XCTAssertEqual(item.durationSeconds, 240)
    }

    func testTappedRowStartsAtItsContextPosition() throws {
        // ADR 0037 §The sources of a context item 3.
        let feed = try decodeFeed(feedJSON(tracks: [("a", "A", nil), ("b", "B", nil)]))
        let context = BrowserContext(kind: .album, feed: feed, tracks: [
            "album/a": try decodeTrack(trackJSON(feed: "album", guid: "a", enclosure: "https://example.com/a.mp3")),
            "album/b": try decodeTrack(trackJSON(feed: "album", guid: "b", enclosure: "https://example.com/b.mp3"))
        ])
        let row = try XCTUnwrap(context.rows.last)
        let index = try XCTUnwrap(row.contextIndex)
        var queue = PlaybackQueue()
        queue.startContext(context.items, at: index)

        XCTAssertEqual(queue.current, row.item)
    }

    func testLibraryReleaseKeepsFeedFieldsAndPlayableSequence() throws {
        let feed = try decodeFeed(json(["data": [
            "feed_guid": "album", "title": "Release title", "release_artist": "Release artist",
            "release_kind": "ep", "release_date": 123456, "image_url": "https://example.com/release.jpg",
            "tracks": [["track_guid": "a", "title": "A"], ["track_guid": "b", "title": "B"], ["track_guid": "c", "title": "C"]]
        ]]))
        let tracks = [
            "album/a": try decodeTrack(trackJSON(feed: "album", guid: "a", enclosure: "https://example.com/a.mp3")),
            "album/b": try decodeTrack(trackJSON(feed: "album", guid: "b", enclosure: nil)),
            "album/c": try decodeTrack(trackJSON(feed: "album", guid: "c", enclosure: "https://example.com/c.mp3"))
        ]
        let context = BrowserContext(kind: .album, feed: feed, tracks: tracks)
        let release = try XCTUnwrap(LibraryRelease(feedGuid: "album", context: context))
        XCTAssertEqual(release.title, "Release title")
        XCTAssertEqual(release.artist, "Release artist")
        XCTAssertEqual(release.typeWord, "EP")
        XCTAssertEqual(release.releaseDate, Date(timeIntervalSince1970: 123456))
        XCTAssertEqual(release.artworkURL?.absoluteString, "https://example.com/release.jpg")
        XCTAssertEqual(release.tracks.map(\.trackGuid), ["a", "c"])
        XCTAssertTrue(release.tracks.allSatisfy { $0.releaseTitle == release.title && $0.releaseDate == release.releaseDate })
        XCTAssertEqual(release.tracks.map(\.durationSeconds), [180, 180])
        XCTAssertNil(LibraryRelease(feedGuid: "album", context: BrowserContext(kind: .playlist, feed: feed, tracks: tracks)))
        XCTAssertNil(LibraryRelease(feedGuid: "album", context: BrowserContext(kind: .album, feed: feed, tracks: [:])))
    }

    /// musicindex ADR 0122 R-CLIENT-2: with no stated kind, the track count of the feed gives the word.
    func testReleaseWithNoStatedKindUsesTheTrackCountOfTheFeed() throws {
        let threeTracks = try decodeFeed(json(["data": [
            "feed_guid": "album", "title": "T",
            "tracks": [["track_guid": "a", "title": "A"], ["track_guid": "b", "title": "B"], ["track_guid": "c", "title": "C"]]
        ]]))
        let context = BrowserContext(kind: .album, feed: threeTracks, tracks: [:])
        XCTAssertEqual(context.release?.typeWord, "Album")
        XCTAssertEqual(context.trackCount, 3)
        let noTracks = try decodeFeed(json(["data": ["feed_guid": "album", "title": "T"]]))
        XCTAssertEqual(BrowserContext(kind: .album, feed: noTracks, tracks: [:]).release?.typeWord, "")
    }

    func testLoadKeepsHeaderValuesFromTheSameFeedRead() async throws {
        let body = json(["data": [
            "feed_guid": "album", "title": "Album", "release_artist": "Artist",
            "publisher_feed_title": "Curator", "publisher_feed_guid": "publisher",
            "image_url": "https://example.com/album.jpg",
            "source_links": [["position": 1, "link_type": "funding", "url": "https://example.com/support"]]
        ]])
        for kind in [BrowserContext.Kind.album, .playlist] {
            let http = FakeMusicIndexHTTP([answer(body)])
            let context = try await BrowserContext.load(
                kind: kind, feedGuid: "album", client: MusicIndexClient(http: http), now: 1
            )
            XCTAssertEqual(context.fundingLinks.map(\.url), ["https://example.com/support"])
            XCTAssertEqual(context.subtitle?.text, kind == .album ? "Artist" : "Curator")
            XCTAssertEqual(context.subtitle?.route, kind == .album
                           ? .artistPublisher(feedGuid: "publisher", name: "Artist")
                           : .curator(feedGuid: "publisher", name: "Curator"))
            XCTAssertEqual(context.imageURL?.absoluteString, "https://example.com/album.jpg")
            let count = await http.callCount()
            XCTAssertEqual(count, 1)
        }
        let empty = BrowserContext(kind: .album, feed: try decodeFeed(feedJSON()), tracks: [:])
        XCTAssertTrue(empty.fundingLinks.isEmpty)
        XCTAssertNil(empty.subtitle)
    }

    func testUnplayableRowKeepsItsImage() throws {
        let feed = try decodeFeed(feedJSON(tracks: [("a", "A", nil)]))
        let track = try decodeTrack(json(["data": [
            "feed_guid": "album", "track_guid": "a", "title": "A",
            "track_image_url": "https://example.com/a.jpg"
        ]]))
        let context = BrowserContext(kind: .album, feed: feed, tracks: ["album/a": track])
        XCTAssertNil(context.rows.first?.item)
        XCTAssertEqual(context.rows.first?.imageURL?.absoluteString, "https://example.com/a.jpg")
    }

    private func fixture(_ name: String) throws -> Data {
        let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors/musicindex")!
        return try Data(contentsOf: url)
    }

    private func decodeFeed(_ data: Data) throws -> FeedResponse {
        try JSONDecoder().decode(MusicIndexObject<FeedResponse>.self, from: data).data
    }

    private func decodeTrack(_ data: Data) throws -> TrackResponse {
        try JSONDecoder().decode(MusicIndexObject<TrackResponse>.self, from: data).data
    }

    private func answer(_ body: Data, status: Int = 200) -> FakeMusicIndexHTTP.Answer {
        .init(status: status, retryAfter: nil, body: body)
    }

    private func answer(_ body: String, status: Int = 200) -> FakeMusicIndexHTTP.Answer {
        answer(Data(body.utf8), status: status)
    }

    private func feedJSON(
        tracks: [(String, String, Int?)] = [], remoteItems: [(String?, String?, String?)] = []
    ) -> Data {
        let trackRows = tracks.map { guid, title, duration in
            ["track_guid": guid, "title": title, "duration_secs": duration as Any? ?? NSNull()] as [String: Any]
        }
        let remoteRows = remoteItems.map { feedGuid, trackGuid, title in
            ["remote_feed_guid": feedGuid as Any? ?? NSNull(), "remote_track_guid": trackGuid as Any? ?? NSNull(), "title": title as Any? ?? NSNull()] as [String: Any]
        }
        return json(["data": [
            "feed_guid": "album", "title": "Album", "tracks": trackRows, "remote_items": remoteRows
        ]])
    }

    private func trackJSON(feed: String, guid: String, enclosure: String?) -> Data {
        json(["data": [
            "feed_guid": feed, "track_guid": guid, "title": "Track \(guid)", "release_artist": "Artist",
            "track_image_url": NSNull(), "image_url": NSNull(), "feed_image_url": NSNull(),
            "duration_secs": 180, "enclosure_url": enclosure as Any? ?? NSNull()
        ]])
    }

    private func json(_ value: [String: Any]) -> Data {
        try! JSONSerialization.data(withJSONObject: value)
    }
}

extension BrowserContextTests {
    func testReleaseKeepsPublisherInputsInResponseOrder() throws {
        let json = #"{"feed_guid":"r","title":"Release","release_artist":"Artist","release_artist_source":"itunes_author","publisher":[{"publisher_feed_guid":"second","direction":"music_to_publisher"},{"publisher_feed_guid":"ignored","direction":"publisher_to_music"},{"publisher_feed_guid":"first","direction":"music_to_publisher"}]}"#
        let feed = try JSONDecoder().decode(FeedResponse.self, from: Data(json.utf8))
        let inputs = BrowserContext.Release(feed: feed).artistInputs
        XCTAssertEqual(inputs.releaseArtist, "Artist")
        XCTAssertEqual(inputs.releaseArtistSource, "itunes_author")
        XCTAssertEqual(inputs.publishers.compactMap(\.releaseLink).map(\.feedGuid), ["second", "first"])
    }
}
