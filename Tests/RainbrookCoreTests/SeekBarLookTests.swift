import XCTest
@testable import RainbrookCore

final class SeekBarLookTests: XCTestCase {
    /// The stored values agree with Rainbrook for Android.
    func testStoredValuesAndTitles() {
        XCTAssertEqual(SeekBarLook.key, "rainbrook.player.seekBar")
        XCTAssertEqual(SeekBarLook.allCases.map(\.rawValue), ["colors", "plain"])
        XCTAssertEqual(SeekBarLook.allCases.map(\.title), ["Colors", "Plain"])
        XCTAssertNil(SeekBarLook(rawValue: "unknown"))
    }
}
