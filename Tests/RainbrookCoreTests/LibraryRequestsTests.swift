import Foundation
import XCTest
@testable import RainbrookCore

final class LibraryRequestsTests: XCTestCase {
    private func item(_ track: String, feed: String, group: MediumGroup = .music) -> QueueItem {
        QueueItem(group: group, feedGuid: feed, trackGuid: track, title: track, audioURL: URL(string: "https://example.org/\(track)")!)
    }

    private func answer(_ guid: String) -> FakeMusicIndexHTTP.Answer {
        let body = Data("""
        {"data":{"feed_guid":"\(guid)","title":"Release \(guid)","release_artist":"Artist \(guid)",
        "feed_url":"https://example.org/rss","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,
        "release_kind":"album","release_date":123,"image_url":"https://example.org/\(guid).jpg"},"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}
        """.utf8)
        return .init(status: 200, retryAfter: nil, body: body)
    }

    private let options = FakeMusicIndexHTTP.Answer(status: 200, retryAfter: nil, body: Data())

    /// The page reads of the add. The binding opens a full release page for each feed and group, so the client also
    /// reads the node options (musicindex ADR 0149 R-PODSEARCH-5).
    private func pagePaths(_ http: FakeMusicIndexHTTP) async -> [String] {
        await http.requestedURLs().map(\.path).filter { $0.contains("/feeds/") }
    }

    func testDistinctFeedsLoadOnceAndTracksKeepPlaylistOrder() async throws {
        let http = FakeMusicIndexHTTP([answer("first"), answer("second")], optionsAnswer: options)
        let items = [item("A", feed: "first"), item("B", feed: "second"), item("C", feed: "first")]
        let tracks = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryTracks(for: items)
        let paths = await pagePaths(http)
        XCTAssertEqual(paths, ["/v1/feeds/first", "/v1/feeds/second"])
        XCTAssertEqual(tracks.map(\.trackGuid), ["A", "B", "C"])
        XCTAssertEqual(tracks.map(\.releaseTitle), ["Release first", "Release second", "Release first"])
        XCTAssertEqual(tracks.map(\.artist), ["", "", ""],
                       "musicindex ADR 0122 R-CLIENT-3 item 1: the release artist is no fallback.")
        XCTAssertTrue(tracks.allSatisfy { $0.typeWord == "Album" && $0.releaseDate == 123 })
    }

    func testFailedSecondFeedThrowsWithoutAResult() async throws {
        let http = FakeMusicIndexHTTP([answer("first"), .init(status: 500, retryAfter: nil, body: Data())],
                                      optionsAnswer: options)
        do {
            _ = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryTracks(for: [item("A", feed: "first"), item("B", feed: "second")])
            XCTFail("Expected a feed error")
        } catch {
            XCTAssertEqual(error as? LibraryAddError, .UnplayableRelease)
        }
        let paths = await pagePaths(http)
        XCTAssertEqual(paths, ["/v1/feeds/first", "/v1/feeds/second"])
    }

    func testABatchContinuesWithoutAFailedPage() async throws {
        let kept = try await MusicIndexClient(http: FakeMusicIndexHTTP([answer("kept")], optionsAnswer: options), scene: await SceneActivity(isActive: true))
            .libraryTracks(for: [item("K", feed: "kept")])[0]
        let failed = FakeMusicIndexHTTP.Answer(status: 500, retryAfter: nil, body: Data())
        let http = FakeMusicIndexHTTP([failed, answer("good")], optionsAnswer: options)
        let batch = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryBatchTracks(for: [
            LibraryBatchItem(item: item("F", feed: "bad").feedPageItem, kept: nil),
            LibraryBatchItem(item: item("K", feed: "kept").feedPageItem, kept: kept),
            LibraryBatchItem(item: item("G", feed: "good").feedPageItem, kept: nil),
        ])
        XCTAssertEqual(batch.tracks.map(\.trackGuid), ["K", "G"], "musicindex ADR 0171 R-QUEUESELECT-2 item 11")
        XCTAssertEqual(batch.unused.map(\.trackGuid), ["F"], "musicindex ADR 0171 R-QUEUESELECT-3 item 7")
        let paths = await pagePaths(http)
        XCTAssertEqual(paths, ["/v1/feeds/bad", "/v1/feeds/good"], "A kept track reads no page.")
    }

    func testACancelStopsABatch() async throws {
        let client = MusicIndexClient(http: FakeMusicIndexHTTP([answer("good")], optionsAnswer: options), scene: await SceneActivity(isActive: true))
        let batch = [LibraryBatchItem(item: item("G", feed: "good").feedPageItem, kept: nil)]
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await client.libraryBatchTracks(for: batch)
        }
        do {
            _ = try await task.value
            XCTFail("A cancelled batch gives a result.")
        } catch { XCTAssertTrue(error is CancellationError) }
    }

    func testEmptyListDoesNotReadAFeed() async throws {
        let http = FakeMusicIndexHTTP([])
        let tracks = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryTracks(for: [])
        XCTAssertTrue(tracks.isEmpty)
        let calls = await http.callCount()
        XCTAssertEqual(calls, 0)
    }
}
