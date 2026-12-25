import XCTest
@testable import RainbrookCore

/// musicindex ADR 0165 R-VIDEO-2 items 1 and 8.
final class VideoFullScreenTests: XCTestCase {
    private func state(after events: [VideoFullScreen.Event]) -> Bool {
        var state = VideoFullScreen()
        events.forEach { state.handle($0) }
        return state.isOpen
    }

    func testATurnOpensAndCloses() {
        XCTAssertTrue(state(after: [.turn(isLandscape: true, canOpen: true)]))
        XCTAssertFalse(state(after: [.turn(isLandscape: true, canOpen: true), .turn(isLandscape: false, canOpen: true)]))
    }

    func testATurnWithNoPictureOrWithASheetDoesNotOpen() {
        XCTAssertFalse(state(after: [.turn(isLandscape: true, canOpen: false)]))
        XCTAssertFalse(state(after: [.turn(isLandscape: true, canOpen: false), .turn(isLandscape: true, canOpen: true)]),
                       "Only a turn opens the full screen, not a new picture in landscape.")
    }

    func testATurnToPortraitClosesAFullScreenThatATapOpened() {
        XCTAssertTrue(state(after: [.tap, .turn(isLandscape: true, canOpen: true)]))
        XCTAssertFalse(state(after: [.tap, .turn(isLandscape: true, canOpen: true), .turn(isLandscape: false, canOpen: true)]))
    }

    func testCloseInLandscapeStaysClosedUntilTheNextTurnToLandscape() {
        let closed: [VideoFullScreen.Event] = [.turn(isLandscape: true, canOpen: true), .close]
        XCTAssertFalse(state(after: closed + [.turn(isLandscape: true, canOpen: true)]))
        XCTAssertFalse(state(after: closed + [.turn(isLandscape: false, canOpen: true)]))
        XCTAssertTrue(state(after: closed + [.turn(isLandscape: false, canOpen: true), .turn(isLandscape: true, canOpen: true)]))
    }

    func testAPlayerScreenThatOpensInLandscapeWaitsForATurn() {
        XCTAssertFalse(state(after: [.appear(isLandscape: true), .turn(isLandscape: true, canOpen: true)]))
        XCTAssertTrue(state(after: [.appear(isLandscape: true), .tap]))
    }

    func testTheEndOfThePictureCloses() {
        XCTAssertFalse(state(after: [.tap, .pictureEnded]))
    }
}
