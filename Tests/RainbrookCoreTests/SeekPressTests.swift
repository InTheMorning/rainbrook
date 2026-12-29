import XCTest
@testable import RainbrookCore

/// musicindex ADR 0176 R-SEEKZOOM-1.
final class SeekPressTests: XCTestCase {
    private func press(x: Double) throws -> SeekPress {
        try XCTUnwrap(SeekPress(x: x, y: 20, width: 300, duration: 600))
    }

    func testATapAndADragUseTheScaleOfTheFullTrack() throws {
        var press = try press(x: 150)
        XCTAssertEqual(press.position, 300)
        press.move(x: 200, y: 20)
        XCTAssertEqual(press.position, 400)
        press.move(x: 900, y: 20)
        XCTAssertEqual(press.position, 600)
        press.move(x: -5, y: 20)
        XCTAssertEqual(press.position, 0)
        XCTAssertNil(press.lensStart)
    }

    func testAPressInTheMoveLimitOpensTheLensAtItsPosition() throws {
        var press = try press(x: 150)
        press.move(x: 158, y: 20)
        XCTAssertTrue(press.hold())
        XCTAssertEqual(try XCTUnwrap(press.lensStart), 316, accuracy: 0.000_1)
        XCTAssertEqual(press.position, 316, accuracy: 0.000_1)
        XCTAssertFalse(press.hold(), "The lens opens one time.")
    }

    func testAPressThatMovedMoreOpensNoLensAlsoAfterItComesBack() throws {
        var across = try press(x: 150)
        across.move(x: 158.5, y: 20)
        across.move(x: 150, y: 20)
        XCTAssertFalse(across.hold())
        XCTAssertNil(across.lensStart)
        var down = try press(x: 150)
        down.move(x: 150, y: 29)
        XCTAssertFalse(down.hold())
    }

    func testTheWidthOfTheBarIsThirtySecondsInTheLens() throws {
        var press = try press(x: 150)
        XCTAssertTrue(press.hold())
        press.move(x: 160, y: 60)
        XCTAssertEqual(press.position, 301, accuracy: 0.000_1)
        press.move(x: 0, y: 20)
        XCTAssertEqual(press.position, 285, accuracy: 0.000_1)
        XCTAssertEqual(press.lensStart, 300)
    }

    func testThePositionStaysInTheTrackInTheLens() throws {
        var first = try press(x: 2)
        XCTAssertTrue(first.hold())
        first.move(x: -200, y: 20)
        XCTAssertEqual(first.position, 0)
        var last = try press(x: 299)
        XCTAssertTrue(last.hold())
        last.move(x: 400, y: 20)
        XCTAssertEqual(last.position, 600)
    }

    func testABarWithNoDurationOrNoWidthTakesNoPress() {
        XCTAssertNil(SeekPress(x: 10, y: 0, width: 300, duration: 0))
        XCTAssertNil(SeekPress(x: 10, y: 0, width: 300, duration: .infinity))
        XCTAssertNil(SeekPress(x: 10, y: 0, width: 0, duration: 60))
    }

    /// The app stopped on 2026-12-29 when a track ended during a hold and the next track was shorter.
    func testTheLensKeepsTheDurationOfTheTouchedTrack() throws {
        var press = try press(x: 270)
        XCTAssertNil(press.lens)
        XCTAssertTrue(press.hold())
        let lens = try XCTUnwrap(press.lens)
        XCTAssertEqual(lens, SeekLens(position: 540, start: 540, duration: 600))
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
