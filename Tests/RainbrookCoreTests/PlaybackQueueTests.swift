import Foundation
import XCTest
@testable import RainbrookCore

final class PlaybackQueueTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUp() {
        tempDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    private func item(_ name: String) -> QueueItem {
        QueueItem(group: .music, feedGuid: "feed", trackGuid: name, title: name, audioURL: URL(string: "https://example.com/\(name).mp3")!)
    }

    func testWithNewIDKeepsAllOtherFields() {
        let original = QueueItem(
            group: .music, feedGuid: "feed", trackGuid: "track", title: "Title", artist: "Artist",
            imageURL: URL(string: "https://example.com/art.jpg"),
            audioURL: URL(string: "https://example.com/audio.mp3")!, durationSeconds: 123
        )
        let copy = original.withNewID()
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertEqual(copy, QueueItem(
            id: copy.id, group: .music, feedGuid: original.feedGuid, trackGuid: original.trackGuid,
            title: original.title, artist: original.artist, imageAddress: original.imageUrl,
            audioURL: original.audioURL!, durationSeconds: original.durationSeconds
        ))
    }

    func testTwoAddsOfOneSourceHaveDifferentIDs() {
        let source = item("same")
        let queue = PlaybackQueue()
        _ = queue.update(event: .addToQueue(items: [source.withNewID()]))
        _ = queue.update(event: .playNext(items: [source.withNewID()]))
        XCTAssertEqual(queue.view().upNext.map(\.trackGuid), [source.trackGuid, source.trackGuid])
        XCTAssertEqual(Set(queue.view().upNext.map(\.id)).count, 2)
        XCTAssertFalse(queue.view().upNext.contains { $0.id == source.id })
    }

    func testFileStoreRoundTripAndInvalidFiles() async throws {
        let fileURL = tempDirectory.appendingPathComponent("queue").appendingPathComponent("queue.json")
        let store = PlaybackQueueFileStore(fileURL: fileURL)
        let queue = PlaybackQueue()
        let context = [item("A"), item("B")]
        _ = queue.update(event: .startContext(items: context, index: 1, title: nil))
        _ = queue.update(event: .addToQueue(items: [item("X")]))
        _ = queue.update(event: .next(endAction: .stop, hasStation: false))
        _ = queue.update(event: .setResumeSeconds(seconds: 12.5))
        await store.save(queue.toJson())

        let loaded = await PlaybackQueueFileStore(fileURL: fileURL).load()
        XCTAssertEqual(loaded.view(), queue.view())
        let missing = await PlaybackQueueFileStore(fileURL: tempDirectory.appendingPathComponent("missing.json")).load()
        XCTAssertEqual(missing.view(), PlaybackQueue().view())

        let badURL = tempDirectory.appendingPathComponent("bad.json")
        try Data("not json".utf8).write(to: badURL)
        let bad = await PlaybackQueueFileStore(fileURL: badURL).load()
        XCTAssertEqual(bad.view(), PlaybackQueue().view())
    }

    func testNegativeRestoreIndexStartsAtZero() {
        let queue = PlaybackQueue()
        let restored = item("restored")
        let entry = IndexedQueueItem(index: -10, item: restored)
        XCTAssertEqual(entry.index, 0)
        _ = queue.update(event: .restoreUpNext(items: [entry]))
        XCTAssertEqual(queue.view().upNext, [restored])
    }

    /// musicindex ADR 0122 R-CLIENT-3: a track with no artist shows "Unknown artist". An episode shows no line.
    func testQueueRowCreditLine() throws {
        let url = try XCTUnwrap(URL(string: "https://example.org/a.mp3"))
        func line(_ group: MediumGroup, artist: String?) -> RowCreditLine? {
            QueueItem(group: group, feedGuid: "feed", trackGuid: "item", title: "Item", artist: artist, audioURL: url).creditLine
        }
        XCTAssertEqual(line(.music, artist: "Artist"), RowCreditLine(text: "Artist", fallback: false))
        XCTAssertEqual(line(.music, artist: nil), RowCreditLine(text: "Unknown artist", fallback: true))
        XCTAssertNil(line(.podcast, artist: nil))
    }
}
