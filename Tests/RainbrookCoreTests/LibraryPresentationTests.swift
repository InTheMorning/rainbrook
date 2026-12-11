import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryPresentationTests: XCTestCase {
    func testCuratorDetailUsesPlatformDateAndEntityColor() {
        let curator = LibraryCuratorData(roles: ["artist"], feedGuid: "c", title: "Artist",
                                         label: "Artist", role: "artist", count: 2, countText: "2 playlists",
                                         newestPlaylistAt: 0)
        let row = LibraryFollowRow(id: "curator:c", follow: Follow(kind: .curator, key: "c", name: "Artist"),
                                   title: "Artist", sortName: "Artist", sortDate: nil, curator: curator,
                                   note: nil, artworkUrl: nil, isFollowed: true,
                                   route: LibraryFollowRoute(kind: .curator, key: "c", name: "Artist"))
        XCTAssertEqual(row.detail(timeZone: TimeZone(secondsFromGMT: 0)!), "Artist · 2 playlists · 1 Jan 1970")
        XCTAssertEqual(row.entityColor, ColorTokens.artist)
        XCTAssertEqual(row.browserRoute, .curator(feedGuid: "c", name: "Artist"))
    }
}
