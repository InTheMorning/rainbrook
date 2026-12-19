import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The crate case file owns the Reverse rule, the order and the names (musicindex ADR 0054 R-LIST-13 and R-LIST-14).
/// These tests check the limit that the app adds and the use of the crate.
final class TrackSectionTests: XCTestCase {
    func testLimitAndReverseBeforeLimit() {
        let section = TrackSection(kind: .release, count: 30)
        XCTAssertEqual(section.indexes(showsAll: false, reversed: false), Array(0..<25))
        XCTAssertEqual(section.indexes(showsAll: true, reversed: false), Array(0..<30))
        XCTAssertEqual(section.indexes(showsAll: false, reversed: true), Array((5..<30).reversed()))
        XCTAssertEqual(section.indexes(showsAll: true, reversed: true), Array((0..<30).reversed()))
        XCTAssertEqual(section.showAllTitle, "Show all 30")
        XCTAssertNil(TrackSection(kind: .release, count: 25).showAllTitle)
        XCTAssertEqual(TrackSection(kind: .release, count: 0).indexes(showsAll: false, reversed: true), [])
    }

    func testTheCrateGivesReverseFromEightTracksAndNotForAPersonalPlaylist() {
        XCTAssertNil(TrackSection(kind: .release, count: 7).reverseItem(reversed: false))
        XCTAssertNotNil(TrackSection(kind: .release, count: 8).reverseItem(reversed: false))
        let personal = TrackSection(kind: .personalPlaylist, count: 30)
        XCTAssertNil(personal.reverseItem(reversed: true))
        XCTAssertEqual(personal.indexes(showsAll: false, reversed: true), Array(0..<25))
        XCTAssertFalse(pageActions(kind: .release, canPlay: true, hasFunding: false, trackCount: 7).menu.contains(.reverseOrder))
        XCTAssertTrue(pageActions(kind: .release, canPlay: true, hasFunding: false, trackCount: 8).menu.contains(.reverseOrder))
    }

    /// musicindex ADR 0054 R-LIST-14 items 1 to 3: the visible word is "Reverse". The name of the sequence is only the
    /// accessible name, and the check mark is the reversed state.
    func testReverseItemShowsTheWordAndNamesTheSequenceForAssistiveTechnology() {
        let release = TrackSection(kind: .release, count: 8).reverseItem(reversed: false)
        XCTAssertEqual(release?.title, "Reverse")
        XCTAssertEqual(release?.accessibleName, "Reverse, now Track Order")
        XCTAssertEqual(release?.isOn, false)
        let playlist = TrackSection(kind: .publicPlaylist, count: 8).reverseItem(reversed: true)
        XCTAssertEqual(playlist?.accessibleName, "Reverse, now Playlist Order, Reversed")
        XCTAssertEqual(playlist?.isOn, true)
        XCTAssertEqual(TrackSection.footer(hasGrayTrack: true), "A gray track cannot play.")
        XCTAssertNil(TrackSection.footer(hasGrayTrack: false))
    }
}
