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
            let cover = try XCTUnwrap(Cover(url.absoluteString, source: source))
            XCTAssertEqual(cover.source, source)
            XCTAssertEqual(CoverRequest(cover: cover, side: 192).downloadURL(imageCache: nil), url)
        }
    }

    func testCopySideAndExactAddress() throws {
        let address = " https://example.com/café cover.jpg "
        let base = "https://images.example/art"
        let cover = try XCTUnwrap(Cover(address, source: .index))
        XCTAssertEqual(cover.address, address)
        XCTAssertEqual(cover.url.absoluteString, "https://example.com/caf%C3%A9%20cover.jpg")
        XCTAssertNil(Cover("   ", source: .index))
        XCTAssertNil(Cover("not a URL", source: .index))
        for (side, expected) in [(1, 192), (192, 192), (193, 512), (512, 512), (1024, 512)] {
            let copy = try XCTUnwrap(CoverRequest(cover: cover, side: side).copy)
            XCTAssertEqual(copy.kind, .copy)
            XCTAssertEqual(copy.side, expected)
            XCTAssertEqual(copy.downloadURL(imageCache: base)?.absoluteString,
                           try coverAddress(base: base, coverUrl: address, side: expected == 192 ? .px192 : .px512))
            XCTAssertNil(copy.downloadURL(imageCache: nil))
            XCTAssertNil(copy.downloadURL(imageCache: "invalid"))
        }
    }

    func testOnlyIndexCoversHaveCopies() throws {
        for source in [CoverSource.privateFeed, .relay] {
            let cover = try XCTUnwrap(Cover(url.absoluteString, source: source))
            let request = CoverRequest(cover: cover, side: 512, kind: .copy)
            XCTAssertNil(request.copy)
            XCTAssertNil(request.downloadURL(imageCache: "https://images.example/art"))
        }
    }

    func testLibraryQueueItemKeepsExactCoverAddress() throws {
        let address = "https://example.com/café cover.jpg"
        var track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "Track", artist: "Artist",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: url)
        track.artworkUrl = address
        XCTAssertEqual(track.queueItem.imageUrl, address)
        XCTAssertEqual(track.queueItem.cover?.address, address)
    }

    func testPrivateShowHasNoCopy() throws {
        let show = LibraryShowRow(isExplicit: false, feedGuid: "private:show", title: "Show", artist: "Host",
                                  artworkUrl: url.absoluteString, isSavedShow: true, episodeCount: 0)
        let cover = try XCTUnwrap(show.cover)
        XCTAssertEqual(cover.source, .privateFeed)
        XCTAssertNil(CoverRequest(cover: cover, side: 192).copy)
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
        let artist = LibraryArtistRow(isExplicit: false, id: "a", title: "Artist", artworkUrl: url.absoluteString, kind: .inferred,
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
