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

    /// ADR 0019: the text of the third line comes later, and no line below it moves.
    func testAnItemWithAnIndexFeedKeepsTheSpaceOfTheThirdLine() {
        func reserves(_ source: TransportSource, _ group: MediumGroup, feed: String = "feed") -> Bool {
            PlayerLayout.reservesThirdLine(source: source, item: QueueItem(
                group: group, feedGuid: feed, trackGuid: "t", title: "T", audioURL: URL(string: "https://example.com/a.mp3")!
            ))
        }
        XCTAssertTrue(reserves(.track, .music))
        XCTAssertTrue(reserves(.episode, .podcast))
        XCTAssertFalse(reserves(.episode, .podcast, feed: "private:feed"))
        XCTAssertFalse(reserves(.icecastStation, .music))
        XCTAssertFalse(PlayerLayout.reservesThirdLine(source: .track, item: nil))
    }
}
