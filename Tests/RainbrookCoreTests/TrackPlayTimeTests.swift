import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class TrackPlayTimeTests: XCTestCase {
    func testReportsElapsedPlayAtFiveSecondsAndFlushesTheRest() {
        var time = TrackPlayTime()
        time.start(trackGuid: "track", position: 22)
        XCTAssertNil(time.sample(position: 26.999, duration: 80))
        XCTAssertEqual(time.sample(position: 27, duration: 80),
                       .played(trackGuid: "track", playedMs: 5_000, durationMs: 80_000))
        XCTAssertNil(time.sample(position: 28, duration: 80))
        XCTAssertEqual(time.finish(position: 28.25, duration: 80),
                       .played(trackGuid: "track", playedMs: 1_250, durationMs: 80_000))
        XCTAssertNil(time.finish(position: 28.25, duration: 80))
    }

    func testSeekAndTrackChangeStartAtTheNewPosition() {
        var time = TrackPlayTime()
        time.start(trackGuid: "first", position: 1)
        XCTAssertEqual(time.finish(position: 4, duration: nil),
                       .played(trackGuid: "first", playedMs: 3_000, durationMs: nil))
        time.start(trackGuid: "first", position: 60)
        XCTAssertEqual(time.finish(position: 62, duration: 80),
                       .played(trackGuid: "first", playedMs: 2_000, durationMs: 80_000))
        time.start(trackGuid: "second", position: 0)
        XCTAssertEqual(time.finish(position: 0.75, duration: 0.75),
                       .played(trackGuid: "second", playedMs: 750, durationMs: 750))
    }

    func testNoGuidOrInvalidPositionGivesNoPlayTime() {
        var time = TrackPlayTime()
        time.start(trackGuid: nil, position: 0)
        XCTAssertNil(time.sample(position: 5, duration: nil))
        time.start(trackGuid: "track", position: .nan)
        XCTAssertNil(time.sample(position: 50, duration: nil))
        XCTAssertEqual(time.finish(position: 51, duration: .infinity),
                       .played(trackGuid: "track", playedMs: 1_000, durationMs: nil))
    }
}
