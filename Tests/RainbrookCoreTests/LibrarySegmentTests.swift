import XCTest
@testable import RainbrookCore

final class LibrarySegmentTests: XCTestCase {
    func testLibrarySegmentsAndDefault() {
        XCTAssertEqual(LibrarySegment.ordered, [.releases, .artists, .tracks, .playlists])
        XCTAssertEqual(LibrarySegment.ordered.map(\.title), ["Releases", "Artists", "Tracks", "Playlists"])
        XCTAssertEqual(LibrarySegment.ordered.map(\.list), [.releases, .artists, .tracks, .playlists])
        XCTAssertEqual(LibrarySegment.initial, .releases)
    }
}
