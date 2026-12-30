import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0034 §The preload of the next item.
final class QueuePreloadTests: XCTestCase {
    private func item(_ name: String, isExplicit: Bool = false) -> QueueItem {
        var item = QueueItem(group: .music, feedGuid: "feed", trackGuid: name, title: name,
                  audioURL: URL(string: "https://example.com/\(name).mp3")!)
        item.isExplicit = isExplicit
        return item
    }

    private func next(_ queue: PlaybackQueue, _ action: QueueEndAction = .stop, hasStation: Bool = true,
                      showExplicit: Bool = false) -> String? {
        QueuePreload.nextItem(in: queue, endAction: action, hasStation: hasStation, showExplicit: showExplicit)?.trackGuid
    }

    func testNextItemFollowsTheQueueAndDoesNotChangeIt() {
        let queue = PlaybackQueue()
        XCTAssertNil(next(queue))
        _ = queue.update(event: .startContext(items: [item("A"), item("B"), item("C")], index: 0, title: nil, clearUpNext: false))
        let before = queue.view()
        XCTAssertEqual(next(queue), "B")
        XCTAssertEqual(queue.view(), before)

        _ = queue.update(event: .addToQueue(items: [item("X"), item("Y")], startIfIdle: nil))
        XCTAssertEqual(next(queue), "X")
        _ = queue.update(event: .moveUpNext(from: [1], to: 0))
        XCTAssertEqual(next(queue), "Y")
        _ = queue.update(event: .removeUpNext(at: [0]))
        XCTAssertEqual(next(queue), "X")
        _ = queue.update(event: .clearUpNext)
        XCTAssertEqual(next(queue), "B")
    }

    func testTheNextItemHasTheIDOfTheItemThatThenPlays() {
        let queue = PlaybackQueue()
        _ = queue.update(event: .startContext(items: [item("A"), item("B")], index: 0, title: nil, clearUpNext: false))
        let preloaded = QueuePreload.nextItem(in: queue, endAction: .stop, hasStation: false, showExplicit: false)
        _ = queue.update(event: .next(endAction: .stop, hasStation: false))
        XCTAssertNotNil(preloaded)
        XCTAssertEqual(preloaded?.id, queue.view().current?.id)
    }

    /// musicindex ADR 0164 R-EXPLICIT-3 items 7 and 11: the track came into the queue while the setting was on.
    func testThePreloadGoesPastAnExplicitItemWithTheSettingOff() {
        let queue = PlaybackQueue()
        _ = queue.update(event: .explicitItems(show: true, playing: false))
        _ = queue.update(event: .startContext(items: [item("A"), item("B", isExplicit: true), item("C")], index: 0, title: nil,
                                              clearUpNext: false))
        XCTAssertEqual(next(queue, showExplicit: true), "B")
        XCTAssertEqual(next(queue), "C")
    }

    func testTheLastItemHasAPreloadOnlyWithRepeat() {
        let queue = PlaybackQueue()
        _ = queue.update(event: .startContext(items: [item("A"), item("B")], index: 1, title: nil, clearUpNext: false))
        XCTAssertNil(next(queue, .stop))
        XCTAssertNil(next(queue, .playStation))
        XCTAssertEqual(next(queue, .repeatContext), "A")
    }

    func testThePreloadStartsNearTheEndWhenTheCurrentItemIsLoaded() {
        XCTAssertFalse(QueuePreload.starts(position: 100, duration: 200, bufferedAhead: 100))
        XCTAssertFalse(QueuePreload.starts(position: 169, duration: 200, bufferedAhead: 31))
        XCTAssertTrue(QueuePreload.starts(position: 170, duration: 200, bufferedAhead: 30))
        XCTAssertTrue(QueuePreload.starts(position: 170, duration: 200, bufferedAhead: 29))
        XCTAssertFalse(QueuePreload.starts(position: 170, duration: 200, bufferedAhead: 20))
    }

    func testThePreloadStartsLateWhenTheCurrentItemIsNotLoaded() {
        XCTAssertFalse(QueuePreload.starts(position: 189, duration: 200, bufferedAhead: 2))
        XCTAssertTrue(QueuePreload.starts(position: 190, duration: 200, bufferedAhead: 2))
    }

    func testTheEarlyLoadStartsWhenFullOrWithSixtySecondsLeft() {
        XCTAssertTrue(QueuePreload.startsEarlyLoad(position: 5, duration: 200, isFullyLoaded: true))
        XCTAssertTrue(QueuePreload.startsEarlyLoad(position: 5, duration: nil, isFullyLoaded: true))
        XCTAssertFalse(QueuePreload.startsEarlyLoad(position: 139, duration: 200, isFullyLoaded: false))
        XCTAssertTrue(QueuePreload.startsEarlyLoad(position: 140, duration: 200, isFullyLoaded: false))
        XCTAssertFalse(QueuePreload.startsEarlyLoad(position: 5, duration: nil, isFullyLoaded: false))
    }

    func testNoPreloadWithNoUsableDuration() {
        XCTAssertFalse(QueuePreload.starts(position: 5, duration: nil, bufferedAhead: 60))
        XCTAssertFalse(QueuePreload.starts(position: 5, duration: .infinity, bufferedAhead: 60))
        XCTAssertFalse(QueuePreload.starts(position: .nan, duration: 10, bufferedAhead: 60))
        XCTAssertFalse(QueuePreload.starts(position: 200, duration: 200, bufferedAhead: 0))
    }
}
