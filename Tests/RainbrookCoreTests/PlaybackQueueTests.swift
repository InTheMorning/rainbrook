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
        _ = queue.update(event: .addToQueue(items: [source.withNewID()], startIfIdle: nil))
        _ = queue.update(event: .playNext(items: [source.withNewID()], startIfIdle: nil))
        XCTAssertEqual(queue.view().upNext.map(\.trackGuid), [source.trackGuid, source.trackGuid])
        XCTAssertEqual(Set(queue.view().upNext.map(\.id)).count, 2)
        XCTAssertFalse(queue.view().upNext.contains { $0.id == source.id })
    }

    func testFileStoreRoundTripAndInvalidFiles() async throws {
        let fileURL = tempDirectory.appendingPathComponent("queue").appendingPathComponent("queue.json")
        let store = PlaybackQueueFileStore(fileURL: fileURL)
        let queue = PlaybackQueue()
        let context = [item("A"), item("B")]
        _ = queue.update(event: .startContext(items: context, index: 1, title: nil, clearUpNext: false))
        _ = queue.update(event: .addToQueue(items: [item("X")], startIfIdle: nil))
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

    func testPlayButtonSetting() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = QueueSettings(defaults: defaults)
        XCTAssertEqual(settings.playButton, .play)
        let cases: [(PlayButtonAction, String, String)] = [
            (.play, "Play", "play.fill"),
            (.playNext, "Play Next", SlideGlyph.playNextSymbol),
            (.addToQueue, "Add to Queue", SlideGlyph.addToQueueSymbol)
        ]
        for (action, title, symbol) in cases {
            settings.playButton = action
            XCTAssertEqual(defaults.string(forKey: QueueSettings.playButtonKey), action.rawValue)
            XCTAssertEqual(QueueSettings(defaults: defaults).playButton, action)
            XCTAssertEqual(action.title, title)
            XCTAssertEqual(action.symbol, symbol)
        }
        defaults.set("unknown", forKey: QueueSettings.playButtonKey)
        XCTAssertEqual(settings.playButton, .play)
    }

    func testShuffledQueueItemsKeepEachItemOnce() {
        let items = [item("A"), item("B"), item("C"), item("A")]
        let shuffled = shuffledQueueItems(items, seed: 42)
        XCTAssertEqual(shuffled.count, items.count)
        XCTAssertEqual(Set(shuffled), Set(items))
        XCTAssertEqual(shuffledQueueItems([], seed: 42), [])
    }

    func testUndoOfPageStartRestoresQueueAndKeepsNewContext() {
        let queue = PlaybackQueue()
        let oldItems = [item("First"), item("Second")]
        let page = [item("Page A"), item("Page B")]
        XCTAssertEqual(queue.update(event: .addToQueue(items: oldItems, startIfIdle: nil)), .none)
        let result = queue.update(event: .startContext(items: page, index: 0, title: "Page", clearUpNext: true))
        guard case .removed(let items) = result else { return XCTFail("Missing removed items") }
        XCTAssertEqual(items.map(\.item), oldItems)
        XCTAssertTrue(queue.view().upNext.isEmpty)

        var pills = UndoPills()
        _ = pills.removed(Removal(item: .track, title: "First", count: 2),
                          undo: .upNext(items), time: .usual, nowMs: 0)
        guard case .putBack(.upNext(let restored)) = pills.undo(number: 1, nowMs: 1).first else {
            return XCTFail("Missing queue undo")
        }
        _ = queue.update(event: .restoreUpNext(items: restored))
        XCTAssertEqual(queue.view().upNext, oldItems)
        XCTAssertEqual(queue.view().context, page)
        XCTAssertEqual(queue.view().current, page.first)
    }

    func testPageAdditionsStartTheItemTheQueueReturns() {
        let queued = item("Queued")
        let page = [item("Page A"), item("Page B")]
        let cases: [(QueueEvent, QueueItem, [QueueItem])] = [
            (.playNext(items: page, startIfIdle: .stopped), page[0], [page[1], queued]),
            (.addToQueue(items: page, startIfIdle: .stopped), queued, page)
        ]
        for (event, current, remaining) in cases {
            let queue = PlaybackQueue()
            XCTAssertEqual(queue.update(event: .addToQueue(items: [queued], startIfIdle: nil)), .none)
            XCTAssertNil(queue.view().current)
            XCTAssertEqual(queue.update(event: event), .play(item: current))
            XCTAssertEqual(queue.view().current, current)
            XCTAssertEqual(queue.view().upNext, remaining)
        }
    }

    /// musicindex ADR 0180 R-CLIENT-3: a track with no artist shows "Unknown artist". An episode shows no line.
    func testQueueRowCreditLine() throws {
        let url = try XCTUnwrap(URL(string: "https://example.org/a.mp3"))
        func parts(_ group: MediumGroup, artist: String?) -> [RowPart] {
            let item = QueueItem(group: group, feedGuid: "feed", trackGuid: "item", title: "Item", artist: artist,
                                 audioURL: url, durationSeconds: 185)
            return item.rowLines(language: "en").flatMap(\.parts)
        }
        XCTAssertEqual(parts(.music, artist: "Artist"), [.credit(text: "Artist", fallback: false)])
        XCTAssertEqual(parts(.music, artist: nil), [.credit(text: "Unknown artist", fallback: true)])
        XCTAssertTrue(parts(.podcast, artist: nil).isEmpty)
    }
}
