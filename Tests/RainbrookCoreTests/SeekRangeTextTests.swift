import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// hls-seek-window-brief part 1 of 2026-12-07: the log shows the seek range and why the seek bar is absent.
final class SeekRangeTextTests: XCTestCase {
    func testRangeTextGivesStartEndAndLength() {
        XCTAssertEqual(SeekRangeText.range(start: 100, end: 112), "seek range 100.0 to 112.0 s (12.0 s)")
        XCTAssertEqual(SeekRangeText.range(start: nil, end: 112), "seek range none")
        XCTAssertEqual(SeekRangeText.range(start: .nan, end: 112), "seek range none")
    }

    func testBarLineGivesTheValuesWhenNoBarShows() throws {
        // A range of 12 s with a target duration of 4 s: the margin of three target durations leaves no bar.
        let short = try? HlsWindow(start: 100, liveEdge: 112, targetDuration: 4, bufferSetting: 30)
        XCTAssertFalse(SeekRangeText.showsBar(short))
        let line = SeekRangeText.barLine(window: short, start: 100, end: 112, targetDuration: 4)
        XCTAssertTrue(line.hasPrefix("Seek bar none: seek range 100.0 to 112.0 s (12.0 s), target duration 4.0 s"), line)
        let long = try HlsWindow(start: 1000, liveEdge: 1120, targetDuration: 4, bufferSetting: 30)
        XCTAssertTrue(SeekRangeText.showsBar(long))
        XCTAssertEqual(SeekRangeText.barLine(window: nil, start: nil, end: nil, targetDuration: nil),
                       "Seek bar none: seek range none, target duration unknown, latest position none")
    }
}
