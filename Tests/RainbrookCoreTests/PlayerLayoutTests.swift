import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0165 R-VIDEO-4.
final class PlayerLayoutTests: XCTestCase {
    func testTheSlotHasAContentForEachSource() {
        XCTAssertEqual(PlayerLayout.SeekSlot(source: .track), .track)
        XCTAssertEqual(PlayerLayout.SeekSlot(source: .episode), .track)
        XCTAssertEqual(PlayerLayout.SeekSlot(source: .episodeWithSongs), .track)
        XCTAssertEqual(PlayerLayout.SeekSlot(source: .hlsStation), .window)
        XCTAssertEqual(PlayerLayout.SeekSlot(source: .icecastStation), .empty,
                       "An Icecast source keeps the slot, and the slot is empty.")
    }

    func testTheSlotHasTheHeightOfTheSeekBarAndTheText() {
        XCTAssertEqual(PlayerLayout.seekSlotHeight(textLine: 20, isAccessibilitySize: false), 64)
        XCTAssertEqual(PlayerLayout.seekSlotHeight(textLine: 30, isAccessibilitySize: true), 118)
        XCTAssertEqual(PlayerLayout.seekSlotHeight(textLine: 50, isAccessibilitySize: true), 144)
    }

    func testIcecastAndHLSKeepTheSpaceOfTheSourceLine() {
        XCTAssertTrue(PlayerLayout.reservesSourceLine(source: .icecastStation))
        XCTAssertTrue(PlayerLayout.reservesSourceLine(source: .hlsStation))
        XCTAssertFalse(PlayerLayout.reservesSourceLine(source: .track))
    }
}
