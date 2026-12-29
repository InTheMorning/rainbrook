import XCTest
@testable import RainbrookCore

/// musicindex ADR 0176 R-SEEKZOOM-1.
final class SeekPressTests: XCTestCase {
    /// The visible bar is from 100 to 128, so the touch area is from 88 to 140.
    private static let onBar = 114.0

    private func press(x: Double) throws -> SeekPress {
        try XCTUnwrap(SeekPress(x: x, width: 300, bar: 100...128, duration: 600))
    }

    /// A press at `x` with the finger pulled up, so the lens is open.
    private func pulledUp(x: Double) throws -> SeekPress {
        var press = try press(x: x)
        press.move(x: x, y: 50, playback: 90)
        XCTAssertNotNil(press.lens)
        return press
    }

    func testATapAndADragUseTheScaleOfTheFullTrackAndOpenNoLens() throws {
        var press = try press(x: 150)
        XCTAssertEqual(press.releasePosition, 300)
        for (x, position) in [(150.0, 300.0), (200, 400), (900, 600), (-5, 0)] {
            press.move(x: x, y: Self.onBar, playback: 90)
            XCTAssertEqual(press.releasePosition, position)
            XCTAssertNil(press.lens)
        }
    }

    func testTheLensOpensMoreThan28PointsAboveTheArea() throws {
        var press = try press(x: 150)
        press.move(x: 160, y: 60, playback: 90)
        XCTAssertNil(press.lens)
        press.move(x: 160, y: 59.9, playback: 90)
        XCTAssertEqual(press.lens, SeekLens(position: 320, start: 90, duration: 600))
        XCTAssertEqual(press.releasePosition, 320)
    }

    func testTheLensClosesLessThan6PointsAboveTheAreaAndTheDragContinues() throws {
        var press = try pulledUp(x: 150)
        press.move(x: 200, y: 82, playback: 91)
        XCTAssertEqual(press.releasePosition, 305)
        XCTAssertNotNil(press.lens)
        press.move(x: 200, y: 82.1, playback: 91)
        XCTAssertNil(press.lens)
        XCTAssertEqual(press.releasePosition, 400)
        press.move(x: 210, y: 50, playback: 92)
        XCTAssertEqual(press.lens, SeekLens(position: 420, start: 92, duration: 600), "The lens opens again.")
    }

    func testAReleaseMoreThan60PointsBelowTheAreaGivesNoSeek() throws {
        var press = try press(x: 150)
        press.move(x: 160, y: 200, playback: 90)
        XCTAssertFalse(press.isCanceled)
        XCTAssertEqual(press.releasePosition, 320)
        press.move(x: 160, y: 200.1, playback: 90)
        XCTAssertTrue(press.isCanceled)
        XCTAssertNil(press.releasePosition)
        press.move(x: 170, y: Self.onBar, playback: 90)
        XCTAssertFalse(press.isCanceled)
        XCTAssertEqual(press.releasePosition, 340)
    }

    func testAFastMoveFromTheLensToFarBelowClosesTheLens() throws {
        var press = try pulledUp(x: 150)
        press.move(x: 150, y: 300, playback: 90)
        XCTAssertNil(press.lens)
        XCTAssertNil(press.releasePosition)
    }

    func testTheWidthOfTheBarIsThirtySecondsInTheLens() throws {
        var press = try pulledUp(x: 150)
        press.move(x: 160, y: 20, playback: 95)
        XCTAssertEqual(try XCTUnwrap(press.releasePosition), 301, accuracy: 0.000_1)
        press.move(x: 0, y: 50, playback: 95)
        XCTAssertEqual(try XCTUnwrap(press.releasePosition), 285, accuracy: 0.000_1)
        XCTAssertEqual(press.lens?.start, 90)
    }

    func testThePositionStaysInTheTrackInTheLens() throws {
        var first = try pulledUp(x: 2)
        first.move(x: -200, y: 50, playback: 90)
        XCTAssertEqual(first.releasePosition, 0)
        var last = try pulledUp(x: 299)
        last.move(x: 400, y: 50, playback: 90)
        XCTAssertEqual(last.releasePosition, 600)
    }

    func testABarWithNoDurationOrNoWidthTakesNoPress() {
        XCTAssertNil(SeekPress(x: 10, width: 300, bar: 0...28, duration: 0))
        XCTAssertNil(SeekPress(x: 10, width: 300, bar: 0...28, duration: .infinity))
        XCTAssertNil(SeekPress(x: 10, width: 0, bar: 0...28, duration: 60))
    }

    /// The app stopped on 2026-12-29 when a track ended during a press and the next track was shorter.
    func testTheLensKeepsTheDurationOfTheTouchedTrack() throws {
        let lens = try XCTUnwrap(pulledUp(x: 270).lens)
        XCTAssertEqual(lens, SeekLens(position: 540, start: 90, duration: 600))
        XCTAssertEqual(lens.frame, 0.875...0.925)
    }

    func testTheLensShowsTenthsAndTheChange() {
        let later = SeekLens(position: 83.46, start: 83.02, duration: 222)
        XCTAssertEqual(later.timeText(), "1:23.4")
        XCTAssertEqual(later.changeText(), "+0.4 s")
        let earlier = SeekLens(position: 59.9, start: 72, duration: 222)
        XCTAssertEqual(earlier.timeText(decimalSeparator: ","), "0:59,9")
        XCTAssertEqual(earlier.changeText(decimalSeparator: ","), "\u{2212}12,1 s")
    }

    func testTheLensShowsMarksAndTheFrameOnlyInTheTrack() {
        let start = SeekLens(position: 5, start: 5, duration: 60)
        XCTAssertEqual(start.window, -10...20)
        XCTAssertEqual(start.marks.map(\.text), ["0:00", "0:05", "0:10", "0:15", "0:20"])
        XCTAssertEqual(start.marks[1].fraction, 0.5, accuracy: 0.000_1)
        XCTAssertEqual(start.frame.lowerBound, 0)
        XCTAssertEqual(start.frame.upperBound, 1.0 / 3, accuracy: 0.000_1)
        let short = SeekLens(position: 4, start: 4, duration: 8)
        XCTAssertEqual(short.marks.map(\.text), ["0:00", "0:05"])
        XCTAssertEqual(short.frame, 0...1)
    }
}
