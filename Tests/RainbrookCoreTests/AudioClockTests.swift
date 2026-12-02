import XCTest
@testable import RainbrookCore

final class AudioClockTests: XCTestCase {
    func testClockFollowsTheMonotonicTimeWithNoPauseAndNoSeek() {
        let clock = AudioClock()
        XCTAssertEqual(clock.time(at: 100), 100)
        XCTAssertFalse(clock.isPaused)
    }

    /// ADR 0036 §The minimum play time: a pause on HLS stops the count, and Play continues it.
    func testPauseStopsTheClockAndResumeContinuesIt() {
        var clock = AudioClock()
        clock.pause(at: 100)
        XCTAssertTrue(clock.isPaused)
        XCTAssertEqual(clock.time(at: 160), 100)
        clock.resume(at: 160)
        XCTAssertEqual(clock.time(at: 170), 110)
        XCTAssertFalse(clock.isPaused)
    }

    func testSecondPauseKeepsTheFirstPauseTime() {
        var clock = AudioClock()
        clock.pause(at: 100)
        clock.pause(at: 130)
        clock.resume(at: 160)
        XCTAssertEqual(clock.time(at: 160), 100)
    }

    func testResumeWithNoPauseDoesNothing() {
        var clock = AudioClock()
        clock.resume(at: 50)
        XCTAssertEqual(clock.time(at: 100), 100)
    }

    /// ADR 0035 §The HLS window item 5: after Back 15 s, audio that waited for time T plays 15 s later.
    func testSeekBackMovesWaitingTimesLater() {
        var clock = AudioClock()
        let dueAt = clock.time(at: 100) + 10
        clock.jump(by: -15)
        XCTAssertEqual(clock.time(at: 125), dueAt)
        XCTAssertEqual(clock.jumpCount, 1)
    }

    /// ADR 0035 §The HLS window item 7: Go live moves forward, so waiting audio plays sooner.
    func testSeekForwardMovesWaitingTimesSooner() {
        var clock = AudioClock()
        let dueAt = clock.time(at: 100) + 30
        clock.jump(by: 20)
        XCTAssertEqual(clock.time(at: 110), dueAt)
    }

    func testSeekDuringPauseKeepsTheClockStopped() {
        var clock = AudioClock()
        clock.pause(at: 100)
        clock.jump(by: -15)
        XCTAssertEqual(clock.time(at: 200), 115 - 30)
        clock.resume(at: 200)
        XCTAssertEqual(clock.time(at: 210), 95)
    }

    func testPositionLostGoesBackToTheMonotonicTime() {
        var clock = AudioClock()
        clock.jump(by: -15)
        clock.pause(at: 50)
        clock.positionLost()
        XCTAssertEqual(clock.jumpCount, 2)
        XCTAssertEqual(clock.lostCount, 1)
        XCTAssertFalse(clock.isPaused)
        XCTAssertEqual(clock.time(at: 100), 100)
    }

    func testNonFiniteJumpDoesNothing() {
        var clock = AudioClock()
        clock.jump(by: .nan)
        XCTAssertEqual(clock.jumpCount, 0)
        XCTAssertEqual(clock.time(at: 100), 100)
    }
}
