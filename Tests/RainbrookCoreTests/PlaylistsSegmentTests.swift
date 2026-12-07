import XCTest
@testable import RainbrookCore

/// ADR 0044 §The Playlists tab items 35 to 37.
final class PlaylistsSegmentTests: XCTestCase {
    func testSegmentsAreQueuePersonalPublicInThatSequence() {
        XCTAssertEqual(PlaylistsSegment.ordered.map(\.title), ["Queue", "Personal", "Public"])
    }

    func testQueueShowsNoSortMenuAndNoViewIcons() {
        let lists = Dictionary(uniqueKeysWithValues: PlaylistsSegment.ordered.map { ($0.title, $0.list) })
        XCTAssertEqual(lists, ["Queue": nil, "Personal": .personalPlaylists, "Public": .publicPlaylists])
    }

    func testTabOpensOnPublicAsBefore() {
        XCTAssertEqual(PlaylistsSegment.initial.title, "Public")
    }
}
