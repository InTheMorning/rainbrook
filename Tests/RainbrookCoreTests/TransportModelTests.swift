import Foundation
import XCTest
@testable import RainbrookCore

final class TransportModelTests: XCTestCase {
    private let states: [PlaybackState] = [
        .stopped, .connecting, .playing, .paused, .interrupted, .failed("failure")
    ]

    func testIcecastControlsAndCommands() {
        let model = TransportModel(source: .icecastStation)
        XCTAssertFalse(model.hasWindow)
        XCTAssertEqual(model.lockCommands, [.play, .pause, .stop, .togglePlayPause])
        XCTAssertEqual(TransportModel.skipBackwardSeconds, 15)
        XCTAssertEqual(states.map(model.mainControl), [.play, .stop, .stop, .stop, .stop, .play])
    }

    func testHLSControlsAndCommands() {
        let model = TransportModel(source: .hlsStation)
        XCTAssertTrue(model.hasWindow)
        XCTAssertEqual(model.lockCommands, [.play, .pause, .togglePlayPause, .skipBackward])
        XCTAssertEqual(states.map(model.mainControl), [.play, .pause, .pause, .play, .play, .play])
    }

    func testIcecastSourceValues() {
        // ADR 0035 §The sources: the Icecast row.
        let model = TransportModel(source: .icecastStation)
        XCTAssertEqual(states.map(model.mainControl), [.play, .stop, .stop, .stop, .stop, .play])
        XCTAssertEqual(model.previousNext, .none)
        XCTAssertEqual(model.seekRange, .none)
        XCTAssertEqual(model.lockCommands, [.play, .pause, .stop, .togglePlayPause])
    }

    func testHLSSourceValues() {
        // ADR 0035 §The sources: the HLS station row.
        let model = TransportModel(source: .hlsStation)
        XCTAssertEqual(states.map(model.mainControl), [.play, .pause, .pause, .play, .play, .play])
        XCTAssertEqual(model.previousNext, .backOnly)
        XCTAssertEqual(model.seekRange, .serverWindow)
        XCTAssertEqual(model.lockCommands, [.play, .pause, .togglePlayPause, .skipBackward])
    }

    func testTrackSourceValues() {
        // ADR 0035 §The sources and §The lock screen: the track rows.
        let model = TransportModel(source: .track)
        XCTAssertEqual(states.map(model.mainControl), [.play, .pause, .pause, .play, .play, .play])
        XCTAssertEqual(model.previousNext, .queueTracks)
        XCTAssertEqual(model.seekRange, .item)
        XCTAssertEqual(
            model.lockCommands,
            [.play, .pause, .togglePlayPause, .nextTrack, .previousTrack, .changePlaybackPosition]
        )
        XCTAssertFalse(model.hasWindow)
    }

    func testPreviousUsesThreeSecondThresholdAndHistory() {
        // ADR 0035 §Previous and Next of a track items 1 and 2: Previous restarts above 3 s.
        var queue = PlaybackQueue()
        let context = (0..<3).map(item)
        queue.startContext(context, at: 0)
        _ = queue.advance()
        _ = queue.advance()

        let historyBeforeRestart = queue.history
        XCTAssertEqual(TransportModel.previous(in: &queue, positionSeconds: 3.1), .restart)
        XCTAssertEqual(queue.history, historyBeforeRestart)
        XCTAssertEqual(queue.current, context[2])

        XCTAssertEqual(TransportModel.previous(in: &queue, positionSeconds: 3), .play(context[1]))
        XCTAssertEqual(queue.history, [context[0]])
        XCTAssertEqual(TransportModel.previous(in: &queue, positionSeconds: 0), .play(context[0]))
        XCTAssertEqual(queue.history, [])
    }

    func testPreviousWithEmptyHistoryRestarts() {
        // ADR 0035 §Previous and Next of a track item 1: empty history restarts the current track.
        var queue = PlaybackQueue()
        let current = item(0)
        queue.startContext([current], at: 0)

        XCTAssertEqual(TransportModel.previous(in: &queue, positionSeconds: 1), .restart)
        XCTAssertEqual(queue.current, current)
        XCTAssertEqual(queue.history, [])
    }

    func testPreviousFromUpNextRestoresContextPosition() {
        // ADR 0035 §Previous and Next of a track item 2: an Up Next item restores its context position.
        var queue = PlaybackQueue()
        let context = (0..<3).map(item)
        let extra = item(3)
        queue.startContext(context, at: 0)
        queue.addToQueue(extra)

        XCTAssertEqual(TransportModel.next(in: &queue), .play(extra))
        XCTAssertEqual(TransportModel.next(in: &queue), .play(context[1]))
        XCTAssertEqual(TransportModel.previous(in: &queue, positionSeconds: 1), .play(extra))
        XCTAssertEqual(queue.current, extra)
        XCTAssertEqual(TransportModel.next(in: &queue), .play(context[1]))
    }

    func testNextAtEndKeepsLastItemCurrent() {
        // ADR 0034 §The end of the queue item 1: the last item stays current at its end.
        var queue = PlaybackQueue()
        let last = item(0)
        queue.startContext([last], at: 0)

        XCTAssertEqual(TransportModel.next(in: &queue), .endOfQueue)
        XCTAssertEqual(queue.current, last)
    }

    private func item(_ index: Int) -> QueueItem {
        QueueItem(
            feedGuid: "feed", trackGuid: "track-\(index)", title: "Track \(index)",
            audioURL: URL(string: "https://example.com/track-\(index).mp3")!
        )
    }
}
