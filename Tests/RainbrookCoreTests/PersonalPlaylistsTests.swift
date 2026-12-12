import Foundation
import XCTest
@testable import RainbrookCore

final class PersonalPlaylistsTests: XCTestCase {
    func testStoreReadsAndWritesBytes() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PersonalPlaylistStore(fileURL: folder.appendingPathComponent("nested/playlists.json"), empty: Data())
        XCTAssertNil(store.readBytes())
        let bytes = Data(#"{"playlists":[]}"#.utf8)
        try store.writeBytes(bytes)
        XCTAssertEqual(store.readBytes(), bytes)
    }

    func testPersonalPlaylistRouteHasNoFollow() {
        let route = BrowserRoute.personalPlaylist(id: "playlist", name: "Night")
        XCTAssertNil(route.follow)
        XCTAssertEqual(route, .personalPlaylist(id: "playlist", name: "Night"))
        XCTAssertNotEqual(route, .personalPlaylist(id: "other", name: "Night"))
    }
}
