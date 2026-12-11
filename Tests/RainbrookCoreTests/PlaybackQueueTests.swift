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
        QueueItem(feedGuid: "feed", trackGuid: name, title: name, audioURL: URL(string: "https://example.com/\(name).mp3")!)
    }

    func testListQueueActionsKeepOrderAndEmptyListsChangeNothing() {
        let a = item("A"), b = item("B"), c = item("C")
        var next = PlaybackQueue()
        next.addToQueue(c)
        next.playNext([a, b])
        XCTAssertEqual(next.upNext, [a, b, c])
        var appended = PlaybackQueue()
        appended.addToQueue(c)
        appended.addToQueue([a, b])
        XCTAssertEqual(appended.upNext, [c, a, b])
        let before = appended
        appended.playNext([])
        appended.addToQueue([])
        XCTAssertEqual(appended, before)
    }

    func testRestoreUpNextAfterClearAndSwipe() {
        let a = item("A"), b = item("B"), c = item("C")
        var queue = PlaybackQueue()
        queue.addToQueue([a, b, c])
        queue.clearUpNext()
        queue.restoreUpNext([IndexedQueueItem(index: 1, item: b), IndexedQueueItem(index: 0, item: a)])
        XCTAssertEqual(queue.upNext, [a, b])
        queue.addToQueue(c)
        queue.removeUpNext(at: IndexSet(integer: 1))
        queue.restoreUpNext([IndexedQueueItem(index: 1, item: b)])
        XCTAssertEqual(queue.upNext, [a, b, c])
    }

    func testRestoreUpNextSkipsCurrentAndDuplicatesAndClampsIndices() {
        let a = item("A"), b = item("B"), c = item("C")
        var queue = PlaybackQueue()
        queue.startContext([a], at: 0)
        queue.addToQueue(b)
        queue.restoreUpNext([IndexedQueueItem(index: 1, item: a), IndexedQueueItem(index: 0, item: b),
                             IndexedQueueItem(index: 100, item: c), IndexedQueueItem(index: 2, item: c)])
        XCTAssertEqual(queue.upNext, [b, c])
        queue.clearUpNext()
        queue.restoreUpNext([IndexedQueueItem(index: -10, item: b)])
        XCTAssertEqual(queue.upNext, [b])
    }

    func testWithNewIDKeepsAllOtherFields() {
        let original = QueueItem(
            feedGuid: "feed", trackGuid: "track", title: "Title", artist: "Artist",
            imageURL: URL(string: "https://example.com/art.jpg"),
            audioURL: URL(string: "https://example.com/audio.mp3")!, durationSeconds: 123
        )
        let copy = original.withNewID()
        XCTAssertNotEqual(copy.id, original.id)
        XCTAssertEqual(copy, QueueItem(
            id: copy.id, feedGuid: original.feedGuid, trackGuid: original.trackGuid,
            title: original.title, artist: original.artist, imageURL: original.imageURL,
            audioURL: original.audioURL, durationSeconds: original.durationSeconds
        ))
    }

    func testTwoAddsOfOneSourceHaveDifferentIDs() {
        let source = item("same")
        var queue = PlaybackQueue()
        queue.addToQueue(source.withNewID())
        queue.playNext(source.withNewID())
        XCTAssertEqual(queue.upNext.map(\.trackGuid), [source.trackGuid, source.trackGuid])
        XCTAssertEqual(Set(queue.upNext.map(\.id)).count, 2)
        XCTAssertFalse(queue.upNext.contains { $0.id == source.id })
    }

    func testContextTitlePersistsAndNewContextClearsIt() throws {
        var queue = PlaybackQueue()
        queue.startContext([item("A"), item("B")], at: 0, title: "Album")
        XCTAssertEqual(queue.contextTitle, "Album")
        queue.addToQueue(item("X"))
        _ = queue.advance()
        XCTAssertEqual(queue.contextTitle, "Album")
        let decoded = try JSONDecoder().decode(PlaybackQueue.self, from: JSONEncoder().encode(queue))
        XCTAssertEqual(decoded, queue)
        queue.startContext([item("C")], at: 0)
        XCTAssertNil(queue.contextTitle)
    }

    func testQueueWithoutContextTitleDecodes() throws {
        var queue = PlaybackQueue()
        queue.startContext([item("A"), item("B")], at: 1, title: "Album")
        queue.addToQueue(item("X"))
        queue.resumeSeconds = 12
        let data = try JSONEncoder().encode(queue)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "contextTitle")
        let decoded = try JSONDecoder().decode(
            PlaybackQueue.self, from: JSONSerialization.data(withJSONObject: object)
        )
        XCTAssertNil(decoded.contextTitle)
        XCTAssertEqual(decoded.current, queue.current)
        XCTAssertEqual(decoded.context, queue.context)
        XCTAssertEqual(decoded.contextPosition, queue.contextPosition)
        XCTAssertEqual(decoded.upNext, queue.upNext)
        XCTAssertEqual(decoded.resumeSeconds, 12)
    }

    func testUpNextPlaysBeforeNextContextItem() {
        var queue = PlaybackQueue()
        let context = [item("A"), item("B")]
        let extra = item("X")
        queue.startContext(context, at: 0)
        queue.addToQueue(extra)

        XCTAssertEqual(queue.advance(), extra)
        XCTAssertEqual(queue.currentOrigin, .upNext)
        XCTAssertEqual(queue.advance(), context[1])
    }

    func testNewContextKeepsUpNext() {
        var queue = PlaybackQueue()
        let extra = item("X")
        queue.addToQueue(extra)
        queue.startContext([item("A")], at: 0)
        queue.startContext([item("B")], at: 0)

        XCTAssertEqual(queue.upNext, [extra])
    }

    func testUpNextDoesNotChangeContextPosition() {
        var queue = PlaybackQueue()
        queue.startContext([item("A"), item("B")], at: 0)
        queue.addToQueue(item("X"))

        _ = queue.advance()

        XCTAssertEqual(queue.contextPosition, 0)
    }

    func testAdvanceAtEndKeepsLastItemCurrent() {
        var queue = PlaybackQueue()
        let last = item("A")
        queue.startContext([last], at: 0)

        XCTAssertNil(queue.advance())
        XCTAssertNil(queue.advance())
        XCTAssertEqual(queue.current, last)
        XCTAssertEqual(queue.contextPosition, 0)
        XCTAssertEqual(queue.history, [])
    }

    func testRestartEmptyContextChangesNothing() {
        var queue = PlaybackQueue()
        queue.addToQueue(item("extra"))
        queue.advance()
        queue.resumeSeconds = 12
        let before = queue
        XCTAssertNil(queue.restartContext())
        XCTAssertEqual(queue, before)
    }

    func testRestartContextAtEndRecordsLastItemAndResetsPosition() {
        var queue = PlaybackQueue()
        let context = [item("A"), item("B"), item("C")]
        queue.startContext(context, at: 0, title: "Album")
        queue.advance()
        queue.advance()
        XCTAssertNil(queue.advance())
        queue.resumeSeconds = 42

        XCTAssertEqual(queue.restartContext(), context[0])
        XCTAssertEqual(queue.current, context[0])
        XCTAssertEqual(queue.contextPosition, 0)
        XCTAssertEqual(queue.currentOrigin, .context)
        XCTAssertEqual(queue.resumeSeconds, 0)
        XCTAssertEqual(queue.history, [context[2], context[1], context[0]])
        XCTAssertEqual(queue.context, context)
        XCTAssertEqual(queue.contextTitle, "Album")
        XCTAssertEqual(queue.previousFromHistory(), context[2])
        XCTAssertEqual(queue.contextPosition, 2)
    }

    func testRestartContextFromUpNextKeepsRemainingItems() {
        var queue = PlaybackQueue()
        let context = [item("A")]
        let extra = item("extra"), remaining = item("remaining")
        queue.startContext(context, at: 0)
        queue.addToQueue([extra, remaining])
        queue.advance()
        XCTAssertEqual(queue.restartContext(), context[0])
        XCTAssertEqual(queue.currentOrigin, .context)
        XCTAssertEqual(queue.history.first, extra)
        XCTAssertEqual(queue.upNext, [remaining])
    }

    func testHistoryKeepsFiftyNewestItemsFirst() {
        var queue = PlaybackQueue()
        let items = (0..<52).map { item("\($0)") }
        queue.startContext(items, at: 0)
        for _ in 0..<51 { _ = queue.advance() }

        XCTAssertEqual(queue.history.count, 50)
        XCTAssertEqual(queue.history.first, items[50])
        XCTAssertEqual(queue.history.last, items[1])
    }

    func testPlayNextAndAddToQueueUseStartAndEnd() {
        var queue = PlaybackQueue()
        let first = item("first")
        let last = item("last")
        queue.addToQueue(last)
        queue.playNext(first)

        XCTAssertEqual(queue.upNext, [first, last])
    }

    func testUpNextEditsKeepContextAndPosition() {
        var queue = PlaybackQueue()
        let context = [item("A"), item("B")]
        queue.startContext(context, at: 1)
        for queuedItem in [item("X"), item("Y"), item("Z")] {
            queue.addToQueue(queuedItem)
        }

        queue.moveUpNext(from: IndexSet(integer: 2), to: 0)
        queue.removeUpNext(at: IndexSet(integer: 1))

        XCTAssertEqual(queue.upNext.map(\.title), ["Z", "Y"])
        queue.clearUpNext()
        XCTAssertTrue(queue.upNext.isEmpty)
        XCTAssertEqual(queue.context, context)
        XCTAssertEqual(queue.contextPosition, 1)
    }

    func testPreviousGoesBackTwoItemsAndPutsLeftItemsBack() {
        var queue = PlaybackQueue()
        let context = [item("A"), item("B"), item("C")]
        let extra = item("X")
        queue.startContext(context, at: 0)
        queue.addToQueue(extra)
        _ = queue.advance()
        _ = queue.advance()

        // ADR 0035 §Previous and Next of a track item 2: an Up Next item gets back the position of its play.
        XCTAssertEqual(queue.previousFromHistory(), extra)
        XCTAssertEqual(queue.currentOrigin, .upNext)
        XCTAssertEqual(queue.contextPosition, 0)
        XCTAssertEqual(queue.upNext, [])
        XCTAssertEqual(queue.history, [context[0]])

        // Item 4: the left Up Next item goes to the start of Up Next.
        XCTAssertEqual(queue.previousFromHistory(), context[0])
        XCTAssertEqual(queue.currentOrigin, .context)
        XCTAssertEqual(queue.contextPosition, 0)
        XCTAssertEqual(queue.upNext, [extra])
        XCTAssertEqual(queue.history, [])
        XCTAssertNil(queue.previousFromHistory())

        XCTAssertEqual(queue.advance(), extra)
        XCTAssertEqual(queue.advance(), context[1])
        XCTAssertEqual(queue.advance(), context[2])
    }

    func testPreviousToItemOfEarlierContextPlaysAsUpNext() {
        var queue = PlaybackQueue()
        let first = [item("A"), item("B")]
        let second = [item("P"), item("Q"), item("R")]
        queue.startContext(first, at: 1)
        queue.startContext(second, at: 2)

        XCTAssertEqual(queue.previousFromHistory(), first[1])
        XCTAssertEqual(queue.currentOrigin, .upNext)
        XCTAssertEqual(queue.contextPosition, 2)
        XCTAssertEqual(queue.context, second)
    }

    func testFileStoreRoundTripAndInvalidFiles() async throws {
        let fileURL = tempDirectory.appendingPathComponent("queue").appendingPathComponent("queue.json")
        let store = PlaybackQueueFileStore(fileURL: fileURL)
        var queue = PlaybackQueue()
        let context = [item("A"), item("B")]
        queue.startContext(context, at: 1)
        queue.addToQueue(item("X"))
        _ = queue.advance()
        queue.resumeSeconds = 12.5
        await store.save(queue)

        let loaded = await PlaybackQueueFileStore(fileURL: fileURL).load()
        XCTAssertEqual(loaded, queue)
        let missing = await PlaybackQueueFileStore(fileURL: tempDirectory.appendingPathComponent("missing.json")).load()
        XCTAssertEqual(missing, PlaybackQueue())

        let badURL = tempDirectory.appendingPathComponent("bad.json")
        try Data("not json".utf8).write(to: badURL)
        let bad = await PlaybackQueueFileStore(fileURL: badURL).load()
        XCTAssertEqual(bad, PlaybackQueue())
    }
}
