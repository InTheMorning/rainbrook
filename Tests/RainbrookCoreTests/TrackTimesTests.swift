import XCTest
@testable import RainbrookCore

final class TrackTimesTests: XCTestCase {
    // Operator finding 10 of 2026-12-07: a tick of a paused track gives the same values, so the player sets no
    // published value and sends no objectWillChange.
    func testPausedTickGivesNoChange() {
        let times = TrackTimes(duration: 240, position: 61.5)
        XCTAssertEqual(times.reading(itemDuration: 240, queueDuration: 240, currentTime: 61.5), times)
        XCTAssertEqual(times.reading(itemDuration: .nan, queueDuration: 240, currentTime: 61.5), times)
    }

    func testPlayingTickChangesOnlyThePosition() {
        let times = TrackTimes(duration: 240, position: 61.5)
        XCTAssertEqual(
            times.reading(itemDuration: 240, queueDuration: nil, currentTime: 62.5),
            TrackTimes(duration: 240, position: 62.5)
        )
    }

    func testDurationFallsBackToTheQueueItem() {
        let times = TrackTimes(duration: nil, position: nil)
        XCTAssertEqual(times.reading(itemDuration: .nan, queueDuration: 180, currentTime: 0).duration, 180)
        XCTAssertNil(times.reading(itemDuration: 0, queueDuration: nil, currentTime: 0).duration)
        XCTAssertNil(times.reading(itemDuration: .infinity, queueDuration: -1, currentTime: 0).duration)
    }

    func testTimeThatIsNotFiniteKeepsThePosition() {
        let times = TrackTimes(duration: 240, position: 12)
        XCTAssertEqual(times.reading(itemDuration: 240, queueDuration: nil, currentTime: .nan).position, 12)
        XCTAssertEqual(times.reading(itemDuration: 240, queueDuration: nil, currentTime: -3).position, 0)
    }

    func testResumePositionAtOrAfterTheEndStartsAtZero() {
        XCTAssertEqual(TrackTimes.resumePosition(180, duration: 180), 0)
        XCTAssertEqual(TrackTimes.resumePosition(200.5, duration: 180), 0)
        XCTAssertEqual(TrackTimes.resumePosition(179.5, duration: 180), 179.5)
    }

    func testResumePositionWithNoValidDurationKeepsThePosition() {
        XCTAssertEqual(TrackTimes.resumePosition(180, duration: nil), 180)
        XCTAssertEqual(TrackTimes.resumePosition(180, duration: .infinity), 180)
        XCTAssertEqual(TrackTimes.resumePosition(180, duration: 0), 180)
    }
}
