import XCTest
@testable import RainbrookCore

final class PlayTimeTextTests: XCTestCase {
    func testDurationTextExamples() {
        XCTAssertEqual(PlayTimeText.text(seconds: 0), "0:00")
        XCTAssertEqual(PlayTimeText.text(seconds: 65), "1:05")
        XCTAssertEqual(PlayTimeText.text(seconds: 600), "10:00")
        XCTAssertEqual(PlayTimeText.text(seconds: 3600), "1:00:00")
        XCTAssertEqual(PlayTimeText.text(seconds: 3725.9), "1:02:05")
        XCTAssertEqual(PlayTimeText.text(seconds: -.infinity), "0:00")
    }
    func testBehindLiveText() {
        XCTAssertEqual(PlayTimeText.behindLive(seconds: 65), "1:05 behind live")
    }
    func testSpokenTextExamples() {
        XCTAssertEqual(PlayTimeText.spoken(seconds: 65), "1 minute 5 seconds")
        XCTAssertEqual(PlayTimeText.spoken(seconds: 1), "1 second")
        XCTAssertEqual(PlayTimeText.spoken(seconds: 0), "0 seconds")
        XCTAssertEqual(PlayTimeText.spoken(seconds: 3725), "1 hour 2 minutes 5 seconds")
        XCTAssertEqual(PlayTimeText.spoken(seconds: 120), "2 minutes")
    }
}
