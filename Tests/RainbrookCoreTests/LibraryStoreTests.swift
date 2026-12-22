import Foundation
import XCTest
@testable import RainbrookCore

final class LibraryStoreTests: XCTestCase {
    private func track(_ guid: String, feed: String = "release") -> LibraryTrack {
        LibraryTrack(
            group: .music, feedGuid: feed, trackGuid: guid, title: "Track \(guid)", artist: "Artist",
            releaseTitle: "Release", typeWord: "Track", releaseDate: Date(timeIntervalSince1970: 100),
            durationSeconds: 123, artworkURL: URL(string: "https://example.org/art.jpg"),
            audioURL: URL(string: "https://example.org/\(guid).mp3")!
        )
    }

    func testQueueItemKeepsPlaybackDataAndGetsANewID() {
        let source = track("1")
        let item = source.queueItem
        XCTAssertEqual(source.id, source.trackGuid)
        XCTAssertEqual(item.feedGuid, source.feedGuid)
        XCTAssertEqual(item.trackGuid, source.trackGuid)
        XCTAssertEqual(item.title, source.title)
        XCTAssertEqual(item.artist, source.artist)
        XCTAssertEqual(item.imageUrl, source.artworkUrl)
        XCTAssertEqual(item.audioURL, source.audioURL)
        XCTAssertEqual(item.durationSeconds, 123)
        XCTAssertNotEqual(item.id, source.queueItem.id)
        let minimal = LibraryTrack(
            group: .music, feedGuid: "f", trackGuid: "t", title: "Title", artist: "Artist", releaseTitle: "Release",
            typeWord: "Track", audioURL: source.audioURL
        )
        XCTAssertNil(minimal.queueItem.durationSeconds)
        XCTAssertNil(minimal.queueItem.imageUrl)
    }

    func testFileStoreReadsAndWritesBytesWithoutEncodingThem() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = JSONFileStore<Data>(fileURL: folder.appendingPathComponent("nested/library.json"), empty: Data())
        XCTAssertNil(store.readBytes())
        let data = Data(#"{"releases":[],"singleTracks":[]}"#.utf8)
        try store.writeBytes(data)
        XCTAssertEqual(store.readBytes(), data)
    }

    func testGenericStoreUsesGivenEmptyValueAndThrowsWhenParentIsAFile() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = JSONFileStore<[String]>(fileURL: folder.appendingPathComponent("nested/file.json"), empty: ["fallback"])
        XCTAssertEqual(store.read(), ["fallback"])
        try store.write(["saved"])
        XCTAssertEqual(store.read(), ["saved"])
        let file = folder.appendingPathComponent("file")
        try Data().write(to: file)
        let bad = JSONFileStore<[String]>(fileURL: file.appendingPathComponent("child"), empty: [])
        XCTAssertThrowsError(try bad.write([]))
    }
}
