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
                group.addTask { try await runner.resolved(kind: kind, feedGuid: "f", group: .music, explicitItems: .showAll) }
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


    func testQueueSkipsARefusedItemBeforeTheSelectedRow() throws {
        let view = page(urls: ["", "https://example.org/b.mp3", "https://example.org/c.mp3"])
        let selected = try XCTUnwrap(view.queue(startingAt: 2))
        XCTAssertEqual(selected.items.map(\.trackGuid), ["t1", "t2"])
        XCTAssertEqual(selected.start, 1)
        XCTAssertNil(view.queue(startingAt: 0))
        XCTAssertEqual(try XCTUnwrap(view.queue()).start, 0)
        XCTAssertEqual(view.items.map(\.trackGuid), ["t1", "t2"])
    }

    func testAPageWithNoPlayableItemHasNoQueue() {
        for view in [page(urls: []), page(urls: [nil, nil]), page(urls: ["", nil])] {
            XCTAssertNil(view.queue())
            XCTAssertNil(view.queue(startingAt: 0))
            XCTAssertTrue(view.items.isEmpty)
        }
    }

    /// A nil URL gives a row with no item. The player refuses an empty URL.
    private func page(urls: [String?]) -> FeedPageView {
        let rows = urls.enumerated().map { index, url in
            let item = url.map {
                FeedPageItem(isExplicit: false, group: .music, feedGuid: "f", trackGuid: "t\(index)", title: "T\(index)", artist: nil,
                             imageUrl: nil, audioUrl: $0, candidates: TrackSources.candidates(audioURL: $0),
                             versions: [], durationSecs: nil)
            }
            return FeedPageRow(playBlock: nil, isExplicit: false, id: UInt64(index), feedGuid: "f", trackGuid: "t\(index)", title: "T\(index)", titleIsFallback: false, artist: nil, artistIsFallback: false,
                               durationSecs: nil, imageUrl: nil, pending: false, item: item, queueIndex: UInt64(index))
        }
        return FeedPageView(hasLiveItem: false, isWithheld: false, explicitNote: nil, hiddenCount: 0, explicitUnknown: false,
                                group: .music, kind: .release, state: .idle, header: nil, footer: nil, release: nil, rows: rows, canPlay: true, addReleaseReason: nil)
    }

    func testFallbackTitleUsesTheMutedColor() {
        var row = FeedPageRow(playBlock: nil, isExplicit: false, id: 0, feedGuid: nil, trackGuid: nil,
                              title: "Track not indexed", titleIsFallback: true, artist: nil, artistIsFallback: false,
                              durationSecs: nil, imageUrl: nil, pending: false, item: nil, queueIndex: nil)
        let notIndexed = FeedPageRowText(row: row, kind: .publicPlaylist, group: .music)
        XCTAssertEqual(notIndexed.title, "Track not indexed")
        XCTAssertTrue(notIndexed.titleIsMuted)
        XCTAssertEqual(notIndexed.layout, .manyReleases)

        row.title = "Song"
        row.titleIsFallback = false
        let indexed = FeedPageRowText(row: row, kind: .release, group: .music)
        XCTAssertFalse(indexed.titleIsMuted)
        XCTAssertEqual(indexed.layout, .oneRelease)
    }

    func testPendingRowsHideTheDuration() {
        let credit = RowPart.credit(text: "Artist", fallback: false)
        let duration = RowPart.duration(secs: 60)
        let line = RowLine(dot: nil, parts: [credit, duration])
        var row = FeedPageRow(playBlock: nil, isExplicit: false, id: 0, feedGuid: nil, trackGuid: nil,
                              title: "Track", titleIsFallback: false, artist: "Artist", artistIsFallback: false,
                              durationSecs: 60, imageUrl: nil, pending: true, item: nil, queueIndex: nil, lines: [line])
        XCTAssertEqual(row.visibleLines, [RowLine(dot: nil, parts: [credit])])
        row.lines = [RowLine(dot: nil, parts: [duration])]
        XCTAssertTrue(row.visibleLines.isEmpty)
        row.lines = [line]
        row.pending = false
        XCTAssertEqual(row.visibleLines, [line])
    }
}
