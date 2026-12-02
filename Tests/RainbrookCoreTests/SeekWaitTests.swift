import XCTest
@testable import RainbrookCore

final class SeekWaitTests: XCTestCase {
    func testGraceEndsTwentySecondsAfterSeek() {
        var wait = SeekWait()
        XCTAssertNil(wait.remaining(at: 0))
        wait.seekStarted(at: 0)
        XCTAssertTrue(wait.excusesWait(at: 0))
        XCTAssertEqual(wait.remaining(at: 0), 20)
        XCTAssertTrue(wait.excusesWait(at: 19.9))
        XCTAssertEqual(try! XCTUnwrap(wait.remaining(at: 19.9)), 0.1, accuracy: 0.0001)
        XCTAssertFalse(wait.excusesWait(at: 20))
        XCTAssertEqual(wait.remaining(at: 20), 0)
    }
    func testAudioEndsWait() {
        var wait = SeekWait()
        wait.seekStarted(at: 0)
        wait.audioPlayed()
        XCTAssertNil(wait.seekTime)
        XCTAssertFalse(wait.excusesWait(at: 1))
        XCTAssertNil(wait.remaining(at: 1))
    }
    func testSecondSeekRestartsWait() {
        var wait = SeekWait()
        wait.seekStarted(at: 0)
        wait.seekStarted(at: 15)
        XCTAssertEqual(wait.seekTime, 15)
        XCTAssertEqual(wait.remaining(at: 15), 20)
        XCTAssertTrue(wait.excusesWait(at: 34.9))
        XCTAssertFalse(wait.excusesWait(at: 35))
    }
}
