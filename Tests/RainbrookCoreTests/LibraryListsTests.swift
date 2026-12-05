import Foundation
import XCTest
@testable import RainbrookCore

final class LibraryListsTests: XCTestCase {
    func testTracksKeepReleaseDatesAndNewestOrder() {
        let old = release("old", date: 100)
        let new = release("new", date: 200)
        let contents = LibraryContents(releases: [old, new])
        let rows = LibraryLists.tracks(contents, sort: .newest)
        XCTAssertEqual(rows.map(\.trackGuid), ["new", "old"])
        XCTAssertEqual(rows.map(\.sortDate), [new.releaseDate, old.releaseDate])
        XCTAssertEqual(LibraryLists.releases(contents, sort: .oldest), [old, new])
    }

    func testPublicSortsEachPartAndKeepsCuratorsFirst() {
        let follows = FollowList(follows: [
            Follow(kind: .playlist, key: "p2", name: "Zulu"),
            Follow(kind: .curator, key: "c2", name: "Yankee"),
            Follow(kind: .playlist, key: "p1", name: "Alpha"),
            Follow(kind: .curator, key: "c1", name: "Bravo")
        ])
        XCTAssertEqual(LibraryLists.publicRows(follows, sort: .aToZ).map(\.follow.key), ["c1", "c2", "p1", "p2"])
        XCTAssertEqual(LibraryLists.publicRows(follows, sort: .zToA).map(\.follow.key), ["c2", "c1", "p2", "p1"])
        for sort in [ListSort.newest, .oldest] {
            XCTAssertEqual(LibraryLists.publicRows(follows, sort: sort).map(\.follow.key), ["c2", "c1", "p2", "p1"])
        }
    }

    func testArtistsExcludePublicFollowsAndHaveNoDate() {
        let follows = FollowList(follows: [
            Follow(kind: .artistPublisher, key: "b", name: "Bravo"),
            Follow(kind: .playlist, key: "p", name: "Playlist"),
            Follow(kind: .artistName, key: "a", name: "Alpha")
        ])
        XCTAssertEqual(LibraryLists.artists(follows, sort: .aToZ).map(\.follow.key), ["a", "b"])
        XCTAssertEqual(LibraryLists.artists(follows, sort: .newest).map(\.follow.key), ["b", "a"])
        XCTAssertTrue(LibraryLists.artists(follows, sort: .oldest).allSatisfy { $0.sortDate == nil })
    }

    private func release(_ guid: String, date: TimeInterval) -> LibraryRelease {
        let date = Date(timeIntervalSince1970: date)
        let track = LibraryTrack(
            feedGuid: guid, trackGuid: guid, title: guid, artist: "Artist", releaseTitle: guid,
            typeWord: "Album", releaseDate: date, audioURL: URL(string: "https://example.com/\(guid).mp3")!
        )
        return LibraryRelease(feedGuid: guid, title: guid, artist: "Artist", typeWord: "Album", releaseDate: date, tracks: [track])
    }
}
