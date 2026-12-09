import Foundation
import XCTest
@testable import RainbrookCore

final class LibraryTrackSourceTests: XCTestCase {
    private func item(_ track: String, feed: String) -> QueueItem {
        QueueItem(feedGuid: feed, trackGuid: track, title: track, audioURL: URL(string: "https://example.org/\(track)")!)
    }

    private func answer(_ guid: String) -> FakeMusicIndexHTTP.Answer {
        let body = Data("""
        {"data":{"feed_guid":"\(guid)","title":"Release \(guid)","release_artist":"Artist \(guid)",
        "feed_url":"https://example.org/rss","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,
        "release_kind":"album","release_date":123,"image_url":"https://example.org/\(guid).jpg"},"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}
        """.utf8)
        return .init(status: 200, retryAfter: nil, body: body)
    }

    func testDistinctFeedsLoadOnceAndTracksKeepPlaylistOrder() async throws {
        let http = FakeMusicIndexHTTP([answer("first"), answer("second")])
        let items = [item("A", feed: "first"), item("B", feed: "second"), item("C", feed: "first")]
        let tracks = try await LibraryTrackSource.tracks(for: items, client: MusicIndexClient(http: http), now: 1)
        let calls = await http.callCount()
        XCTAssertEqual(calls, 2)
        XCTAssertEqual(tracks.map(\.trackGuid), ["A", "B", "C"])
        XCTAssertEqual(tracks.map(\.releaseTitle), ["Release first", "Release second", "Release first"])
        XCTAssertEqual(tracks.map(\.artist), ["Artist first", "Artist second", "Artist first"])
        XCTAssertTrue(tracks.allSatisfy { $0.typeWord == "Album" && $0.releaseDate == Date(timeIntervalSince1970: 123) })
    }

    func testFailedSecondFeedThrowsWithoutAResult() async throws {
        let http = FakeMusicIndexHTTP([answer("first"), .init(status: 500, retryAfter: nil, body: Data())])
        do {
            _ = try await LibraryTrackSource.tracks(
                for: [item("A", feed: "first"), item("B", feed: "second")], client: MusicIndexClient(http: http), now: 1
            )
            XCTFail("Expected a feed error")
        } catch {
            XCTAssertEqual(error as? LibraryAddError, .unplayableRelease)
        }
        let calls = await http.callCount()
        XCTAssertEqual(calls, 2)
    }

    func testEmptyListDoesNotReadAFeed() async throws {
        let http = FakeMusicIndexHTTP([])
        let tracks = try await LibraryTrackSource.tracks(for: [], client: MusicIndexClient(http: http), now: 1)
        XCTAssertTrue(tracks.isEmpty)
        let calls = await http.callCount()
        XCTAssertEqual(calls, 0)
    }
}
