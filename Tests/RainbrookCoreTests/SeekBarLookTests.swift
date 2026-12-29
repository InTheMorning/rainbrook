import XCTest
@testable import RainbrookCore

final class SeekBarLookTests: XCTestCase {
    /// The stored values agree with Rainbrook for Android.
    func testStoredValuesAndTitles() {
        XCTAssertEqual(SeekBarLook.key, "rainbrook.player.seekBar")
        XCTAssertEqual(SeekBarLook.allCases.map(\.rawValue), ["colors", "plain"])
        XCTAssertEqual(SeekBarLook.allCases.map(\.title), ["Colors", "Plain"])
        XCTAssertEqual(SeekBarLook.initial, .plain, "musicindex ADR 0176 R-MOODBAR-4 item 1: the default is Plain.")
        XCTAssertNil(SeekBarLook(rawValue: "unknown"))
    }

    /// musicindex ADR 0176 R-MOODBAR-4 items 3 and 4.
    func testPlainGivesNoSourceForTheColorCalculation() {
        XCTAssertNil(SeekBarLook.plain.colorSource("track"))
        XCTAssertEqual(SeekBarLook.colors.colorSource("track"), "track")
    }
}
