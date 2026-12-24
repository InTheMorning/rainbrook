import RainbrookCore
import XCTest

final class VideoControlsTests: XCTestCase {
    private let start = ContinuousClock.now

    func testOpenShowsControlsUntilThreeSecondsOfPlayback() {
        var controls = VideoControls()
        controls.handle(.open(isPlaying: true, assistiveControlIsOn: false), at: start)
        XCTAssertTrue(controls.isVisible)
        XCTAssertEqual(controls.deadline, at(3))
        controls.handle(.time, at: at(2))
        XCTAssertTrue(controls.isVisible)
        controls.handle(.time, at: at(3))
        XCTAssertFalse(controls.isVisible)
        XCTAssertNil(controls.deadline)
    }

    func testTapHidesControlsAndNextTapStartsNewDeadline() {
        var controls = VideoControls()
        controls.handle(.open(isPlaying: true, assistiveControlIsOn: false), at: start)
        controls.handle(.tap, at: at(1))
        XCTAssertFalse(controls.isVisible)
        XCTAssertNil(controls.deadline)
        controls.handle(.tap, at: at(2))
        XCTAssertTrue(controls.isVisible)
        XCTAssertEqual(controls.deadline, at(5))
        controls.handle(.time, at: at(3))
        XCTAssertTrue(controls.isVisible)
        controls.handle(.time, at: at(5))
        XCTAssertFalse(controls.isVisible)
    }

    func testConnectingAndPausedPlaybackKeepControlsVisible() {
        var controls = VideoControls()
        controls.handle(.open(isPlaying: false, assistiveControlIsOn: false), at: start)
        XCTAssertNil(controls.deadline)
        controls.handle(.time, at: at(4))
        XCTAssertTrue(controls.isVisible)

        controls.handle(.playbackChanged(isPlaying: true), at: at(5))
        XCTAssertEqual(controls.deadline, at(8))
        controls.handle(.playbackChanged(isPlaying: false), at: at(7))
        XCTAssertNil(controls.deadline)
        controls.handle(.time, at: at(9))
        XCTAssertTrue(controls.isVisible)

        controls.handle(.playbackChanged(isPlaying: true), at: at(10))
        XCTAssertEqual(controls.deadline, at(13))
        controls.handle(.time, at: at(13))
        XCTAssertFalse(controls.isVisible)
    }

    func testDragKeepsControlsVisibleUntilThreeSecondsAfterRelease() {
        var controls = VideoControls()
        controls.handle(.open(isPlaying: true, assistiveControlIsOn: false), at: start)
        controls.handle(.dragChanged(true), at: at(2))
        XCTAssertNil(controls.deadline)
        controls.handle(.time, at: at(4))
        XCTAssertTrue(controls.isVisible)
        controls.handle(.dragChanged(false), at: at(5))
        XCTAssertEqual(controls.deadline, at(8))
        controls.handle(.time, at: at(8))
        XCTAssertFalse(controls.isVisible)
    }

    func testAssistiveControlKeepsControlsVisibleAndRestoresHiddenControls() {
        var controls = VideoControls()
        controls.handle(.open(isPlaying: true, assistiveControlIsOn: true), at: start)
        XCTAssertNil(controls.deadline)
        controls.handle(.time, at: at(4))
        XCTAssertTrue(controls.isVisible)

        controls.handle(.assistiveControlChanged(isOn: false), at: at(5))
        XCTAssertEqual(controls.deadline, at(8))
        controls.handle(.time, at: at(8))
        XCTAssertFalse(controls.isVisible)
        controls.handle(.assistiveControlChanged(isOn: true), at: at(9))
        XCTAssertTrue(controls.isVisible)
        XCTAssertNil(controls.deadline)
    }

    func testControlUseRestartsDeadline() {
        var controls = VideoControls()
        controls.handle(.open(isPlaying: true, assistiveControlIsOn: false), at: start)
        controls.handle(.useControl, at: at(2))
        XCTAssertEqual(controls.deadline, at(5))
        controls.handle(.time, at: at(3))
        XCTAssertTrue(controls.isVisible)
        controls.handle(.time, at: at(5))
        XCTAssertFalse(controls.isVisible)
    }

    private func at(_ seconds: Int) -> ContinuousClock.Instant {
        start.advanced(by: .seconds(seconds))
    }
}
