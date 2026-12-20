import Foundation
import XCTest
@testable import RainbrookCore

final class CoverTests: XCTestCase {
    private let url = URL(string: "https://example.com/cover.jpg")!

    func testAllAppCoversUseBrowserArtwork() throws {
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Rainbrook")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil))
        for case let file as URL in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            XCTAssertFalse(source.contains("AsyncImage("),
                           "ADR 0049: \(file.lastPathComponent) uses AsyncImage. Use BrowserArtwork for covers.")
        }
    }

    func testSidesAndDecodedDimensions() {
        XCTAssertEqual(CoverSide.all, [192, 512, 768, 1024])
        XCTAssertEqual(CoverSide.glow, 192)
        XCTAssertEqual(CoverSide.side(forPixels: 48 * 3), 192)
        XCTAssertEqual(CoverSide.side(forPixels: 160 * 3), 512)
        XCTAssertEqual(CoverSide.side(forPixels: 512), 512)
        XCTAssertEqual(CoverSide.side(forPixels: 513), 768)
        XCTAssertEqual(CoverSide.side(forPixels: 769), 1024)
        XCTAssertEqual(CoverSide.side(forPixels: .infinity), 1024)
        XCTAssertEqual(CoverSide.decodedLongestEdge(width: 1400, height: 1400, side: 192), 192)
        XCTAssertEqual(CoverSide.decodedLongestEdge(width: 2800, height: 1400, side: 192), 384)
        XCTAssertEqual(CoverSide.decodedLongestEdge(width: 1400, height: 2800, side: 192), 384)
        XCTAssertEqual(CoverSide.decodedLongestEdge(width: 100, height: 50, side: 192), 100)
        XCTAssertEqual(CoverSide.decodedLongestEdge(width: 40, height: 40, side: 192), 40)
        XCTAssertEqual(CoverSide.decodedLongestEdge(width: 10000, height: 1, side: 512), 1024)
        XCTAssertEqual(CoverSide.decodedLongestEdge(width: 0, height: 10, side: 192), 192)
        XCTAssertEqual(CoverSide.decodedLongestEdge(width: 10, height: -1, side: 192), 192)
    }

    func testCoverPreservesSourceAndOriginalAddress() throws {
        XCTAssertNil(Cover(nil, source: .index))
        for source in [CoverSource.index, .privateFeed, .relay] {
            let cover = try XCTUnwrap(Cover(url, source: source))
            XCTAssertEqual(cover.source, source)
            XCTAssertEqual(CoverRequest(cover: cover, side: 192).downloadURL, url)
        }
    }

    func testPrivateFeedSourcesComeFromParsedItems() throws {
        for index in [0, 1, 2] {
            var feed = try PrivateFeedVector.parsed(index)
            feed.imageUrl = url.absoluteString
            for item in feed.items.indices { feed.items[item].imageUrl = url.absoluteString }
            let release = LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url))
            XCTAssertEqual(release.cover?.source, .privateFeed)
            XCTAssertFalse(release.tracks.isEmpty)
            for track in release.tracks {
                XCTAssertEqual(track.cover?.source, .privateFeed)
                XCTAssertEqual(track.queueItem.cover?.source, .privateFeed)
            }
        }
    }

    func testIndexAndQueueSources() {
        let track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "Track", artist: "Artist",
                                 releaseTitle: "Release", typeWord: "Album", artworkURL: url, audioURL: url)
        let release = LibraryRelease(group: .music, feedGuid: "f", title: "Release", artist: "Artist", typeWord: "Album",
                                     artworkURL: url, tracks: [track])
        let artist = LibraryArtistRow(id: "a", title: "Artist", artworkUrl: url.absoluteString, kind: .inferred,
                                     route: nil, sortDate: nil, feedGuids: [], releaseIds: [], singleTrackIds: [])
        XCTAssertEqual(track.cover?.source, .index)
        XCTAssertEqual(release.cover?.source, .index)
        XCTAssertEqual(artist.cover?.source, .index)
        XCTAssertEqual(track.queueItem.cover?.source, .index)
        for (feed, track) in [("private:f", "t"), ("f", "private:t")] {
            let item = QueueItem(group: .music, feedGuid: feed, trackGuid: track, title: "Track", imageURL: url, audioURL: url)
            XCTAssertEqual(item.cover?.source, .privateFeed)
        }
    }
}
