import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class FeedPageTests: XCTestCase {
    func testRunnerResolvesReleaseAndPlaylistRows() async throws {
        for kind in [FeedPageKind.release, .publicPlaylist] {
            let entries: String = kind == .release
                ? #""tracks":[{"track_guid":"a","title":"Entry"},{"track_guid":"missing","title":"Unavailable"}]"#
                : #""remote_items":[{"position":0,"source":"podcast_remoteitem","remote_feed_guid":"f","remote_track_guid":"a","remote_track_title":"Entry"},{"position":1,"source":"podcast_remoteitem","remote_feed_guid":"f","remote_track_title":"Unavailable"}]"#
            let feed = Data("""
            {"data":{"feed_guid":"f","title":"Album","feed_url":"https://example.org/rss",
            "copy_count":0,"created_at":0,"updated_at":0,"explicit":false,\(entries)},"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}
            """.utf8)
            let track = Data(#"{"data":{"feed_guid":"f","track_guid":"a","title":"Resolved","feed_title":"Album","track_artist":"Band","enclosure_url":"https://example.org/a.mp3","created_at":0,"updated_at":0,"explicit":false},"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}"#.utf8)
            let http = FakeMusicIndexHTTP([
                .init(status: 200, retryAfter: nil, body: feed),
                .init(status: 200, retryAfter: nil, body: track),
                .init(status: 404, retryAfter: nil, body: Data())
            ])
            let runner = ListRunner(list: FeedPage(baseUrl: "https://example.org"), http: http)
            let view = try await withThrowingTaskGroup(of: FeedPageView.self) { group in
                group.addTask { try await runner.resolved(kind: kind, feedGuid: "f") }
                group.addTask {
                    try await Task.sleep(for: .seconds(3))
                    throw URLError(.timedOut)
                }
                defer { group.cancelAll() }
                return try await group.next()!
            }
            XCTAssertEqual(view.rows.map(\.title), ["Resolved", "Unavailable"])
            XCTAssertEqual(view.rows.map(\.pending), [false, false])
            XCTAssertEqual(view.rows.map(\.queueIndex), [0, nil])
            XCTAssertEqual(view.items.map(\.trackGuid), ["a"])
            XCTAssertEqual(view.items.first?.artist, "Band")
            let urls = await http.requestedURLs()
            XCTAssertEqual(urls.count, kind == .release ? 3 : 2)
            XCTAssertEqual(urls[1].path, "/v1/feeds/f/tracks/a")
        }
    }

    func testSavedAlbumKeepsLiteralStoredValues() throws {
        let publisher = ReleasePublisherLink(feedGuid: "p", remoteFeedTitle: "Band", remoteReleaseArtist: "Band",
                                             remoteReleaseArtistSource: "itunes_author", twoWayValidated: true,
                                             roleAgreement: "both", publisherRel: "artist", musicRel: "artist")
        let model = FeedPageRelease(feedGuid: "f", title: "Album", releaseDate: 123,
                                    imageUrl: "https://example.org/album.jpg", releaseKind: "album", trackCount: 3,
                                    typeWord: "Album", releaseArtist: "Band", releaseArtistSource: "itunes_author",
                                    publishers: [publisher])
        let first = FeedPageItem(feedGuid: "f", trackGuid: "a", title: "A", artist: "Solo artist",
                                 imageUrl: "https://example.org/a.jpg", audioUrl: "https://example.org/a.mp3", durationSecs: 180)
        let last = FeedPageItem(feedGuid: "f", trackGuid: "c", title: "C", artist: nil,
                                imageUrl: nil, audioUrl: "https://example.org/c.mp3", durationSecs: nil)
        let rows = [first, nil, last].enumerated().map { index, item in
            FeedPageRow(id: UInt64(index), title: item?.title ?? "Unavailable", titleIsFallback: false, artist: item?.artist,
                        artistIsFallback: false, durationSecs: item?.durationSecs, imageUrl: item?.imageUrl,
                        pending: false, item: item, queueIndex: item == nil ? nil : (index == 0 ? 0 : 1))
        }
        let saved = try XCTUnwrap(LibraryRelease(feedGuid: "f", release: model, rows: rows))
        let inputs = try LibraryArtistInputs(feed: JSONDecoder().decode(FeedResponse.self, from: Data(#"{"feed_guid":"f","title":"Album","release_artist":"Band","release_artist_source":"itunes_author","publisher":[{"publisher_feed_guid":"p","remote_feed_title":"Band","direction":"music_to_publisher","remote_release_artist":"Band","remote_release_artist_source":"itunes_author","two_way_validated":true,"role_agreement":"both","publisher_rel":"artist","music_rel":"artist"}]}"#.utf8)))
        let expected = LibraryRelease(
            feedGuid: "f", title: "Album", artist: "Band", typeWord: "Album", releaseDate: Date(timeIntervalSince1970: 123),
            artworkURL: URL(string: "https://example.org/album.jpg"), tracks: [
                LibraryTrack(feedGuid: "f", trackGuid: "a", title: "A", artist: "Solo artist", releaseTitle: "Album",
                             typeWord: "Album", releaseDate: Date(timeIntervalSince1970: 123), durationSeconds: 180,
                             artworkURL: URL(string: "https://example.org/a.jpg"), audioURL: URL(string: "https://example.org/a.mp3")!,
                             artistInputs: inputs, releaseKind: "album", trackCount: 3),
                LibraryTrack(feedGuid: "f", trackGuid: "c", title: "C", artist: "Band", releaseTitle: "Album",
                             typeWord: "Album", releaseDate: Date(timeIntervalSince1970: 123), durationSeconds: nil,
                             artworkURL: URL(string: "https://example.org/album.jpg"), audioURL: URL(string: "https://example.org/c.mp3")!,
                             artistInputs: inputs, releaseKind: "album", trackCount: 3)
            ], artistInputs: inputs, releaseKind: "album", trackCount: 3)
        XCTAssertEqual(saved, expected)
        XCTAssertNil(LibraryRelease(feedGuid: "f", release: model, rows: []))
    }

    func testQueuePositionsSkipAnItemThatSwiftCannotRead() {
        let urls = ["", "https://example.org/b.mp3", "https://example.org/c.mp3"]
        let rows = urls.enumerated().map { index, url in
            let item = FeedPageItem(feedGuid: "f", trackGuid: "t\(index)", title: "T\(index)", artist: nil,
                                    imageUrl: nil, audioUrl: url, durationSecs: nil)
            return FeedPageRow(id: UInt64(index), title: item.title, titleIsFallback: false, artist: nil, artistIsFallback: false,
                               durationSecs: nil, imageUrl: nil, pending: false, item: item, queueIndex: UInt64(index))
        }
        let view = FeedPageView(kind: .release, state: .idle, header: nil, release: nil, rows: rows, canPlay: true)
        XCTAssertEqual(view.queue.items.map(\.trackGuid), ["t1", "t2"])
        XCTAssertEqual(view.queue.positions, [1: 0, 2: 1])
    }

    func testFallbackTextHasTheMutedStyle() {
        func row(title: String, titleIsFallback: Bool, artist: String?, artistIsFallback: Bool) -> FeedPageRow {
            FeedPageRow(id: 0, title: title, titleIsFallback: titleIsFallback, artist: artist,
                        artistIsFallback: artistIsFallback, durationSecs: nil, imageUrl: nil, pending: false,
                        item: nil, queueIndex: nil)
        }
        let notIndexed = FeedPageRowText(
            row: row(title: "Track not indexed", titleIsFallback: true, artist: "Unknown artist", artistIsFallback: true),
            kind: .publicPlaylist)
        XCTAssertEqual(notIndexed.title, "Track not indexed")
        XCTAssertTrue(notIndexed.titleIsMuted)
        XCTAssertEqual(notIndexed.subtitle, "Unknown artist")
        XCTAssertTrue(notIndexed.subtitleIsMuted)

        let indexed = FeedPageRowText(
            row: row(title: "Song", titleIsFallback: false, artist: "Band", artistIsFallback: false), kind: .publicPlaylist)
        XCTAssertFalse(indexed.titleIsMuted)
        XCTAssertFalse(indexed.subtitleIsMuted)

        let release = FeedPageRowText(
            row: row(title: "Song", titleIsFallback: false, artist: "Unknown artist", artistIsFallback: true), kind: .release)
        XCTAssertEqual(release.subtitle, "")
        XCTAssertFalse(release.subtitleIsMuted)
    }
}
