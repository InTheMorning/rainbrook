import XCTest
@testable import RainbrookCore

final class TrackSectionTests: XCTestCase {
    func testLimitAndReverseBeforeLimit() {
        let section = TrackSection(count: 30, reversible: true)
        XCTAssertEqual(section.indexes(showsAll: false, reversed: false), Array(0..<25))
        XCTAssertEqual(section.indexes(showsAll: true, reversed: false), Array(0..<30))
        XCTAssertEqual(section.indexes(showsAll: false, reversed: true), Array((5..<30).reversed()))
        XCTAssertEqual(section.indexes(showsAll: true, reversed: true), Array((0..<30).reversed()))
        XCTAssertEqual(section.showAllTitle, "Show all 30")
        XCTAssertNil(TrackSection(count: 25, reversible: true).showAllTitle)
        XCTAssertFalse(TrackSection(count: 7, reversible: true).hasReverse)
        XCTAssertTrue(TrackSection(count: 8, reversible: true).hasReverse)
        let personal = TrackSection(count: 30, reversible: false)
        XCTAssertFalse(personal.hasReverse)
        XCTAssertEqual(personal.indexes(showsAll: false, reversed: true), Array(0..<25))
        XCTAssertEqual(TrackSection(count: 0, reversible: true).indexes(showsAll: false, reversed: true), [])
    }

    func testAccessibleNamesAndGrayFooter() {
        XCTAssertEqual(TrackSection.reverseName(kind: .release, reversed: false), "Reverse, now Track Order")
        XCTAssertEqual(TrackSection.reverseName(kind: .release, reversed: true), "Reverse, now Track Order, Reversed")
        XCTAssertEqual(TrackSection.reverseName(kind: .publicPlaylist, reversed: false), "Reverse, now Playlist Order")
        XCTAssertEqual(TrackSection.reverseName(kind: .publicPlaylist, reversed: true), "Reverse, now Playlist Order, Reversed")
        XCTAssertEqual(TrackSection.footer(hasGrayTrack: true), "A gray track cannot play.")
        XCTAssertNil(TrackSection.footer(hasGrayTrack: false))
    }

    /// musicindex ADR 0054 R-LIST-14 items 1 to 3: the visible word is "Reverse". The name of the sequence is only the
    /// accessible name, and the check mark is the reversed state.
    func testReverseMenuItemShowsTheWordAndNamesTheSequenceForAssistiveTechnology() {
        XCTAssertEqual(TrackSection.reverseItem(kind: .release, reversed: false),
                       .init(title: "Reverse", accessibilityLabel: "Reverse, now Track Order", isOn: false))
        XCTAssertEqual(TrackSection.reverseItem(kind: .publicPlaylist, reversed: true),
                       .init(title: "Reverse", accessibilityLabel: "Reverse, now Playlist Order, Reversed", isOn: true))
    }
}
