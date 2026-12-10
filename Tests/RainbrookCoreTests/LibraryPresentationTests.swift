import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryPresentationTests: XCTestCase {
    func testMergeSectionsKeepsCurrentOrderAndEarlierRows() {
        let before = [LibrarySection(letter: "A", ids: ["old-a"]),
                      LibrarySection(letter: "B", ids: ["old-b"]),
                      LibrarySection(letter: "C", ids: ["shared", "old-c"])]
        let current = [LibrarySection(letter: "A", ids: ["new-a"]),
                       LibrarySection(letter: "C", ids: ["shared", "new-c"]),
                       LibrarySection(letter: "D", ids: ["new-d"])]
        XCTAssertEqual(LibraryPresentation.mergeSections(before: before, current: current), [
            LibrarySection(letter: "A", ids: ["new-a", "old-a"]),
            LibrarySection(letter: "B", ids: ["old-b"]),
            LibrarySection(letter: "C", ids: ["shared", "new-c", "old-c"]),
            LibrarySection(letter: "D", ids: ["new-d"])
        ])
    }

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
