import XCTest
@testable import RainbrookCore

final class LibrarySegmentTests: XCTestCase {
    func testLibrarySegmentsAndDefault() {
        XCTAssertEqual(LibraryList.ordered, [.releases, .artists, .tracks, .playlists])
        XCTAssertEqual(LibraryList.ordered.map(\.title), ["Releases", "Artists", "Tracks", "Playlists"])
        XCTAssertEqual(LibraryList.ordered.map(\.list), [.releases, .artists, .tracks, .playlists])
        XCTAssertEqual(LibraryList.initial, .releases)
    }
}
