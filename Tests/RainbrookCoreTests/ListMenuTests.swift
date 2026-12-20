import Foundation
import XCTest
@testable import RainbrookCore

final class ListMenuTests: XCTestCase {
    func testReleaseMenuGroupsEntriesAndSymbols() {
        let menu = ListMenu(list: .releases)
        XCTAssertEqual(menu.groups.map(\.title), ["Sort", "Show", "View"])
        XCTAssertEqual(menu.groups.map { $0.entries.map(\.title) }, [
            ["Newest", "Oldest", "A to Z", "Z to A"],
            ["All releases", "Downloaded only", "Private feeds only"],
            ["Rows", "Tiles"]
        ])
        XCTAssertEqual(menu.groups[1].entries, ReleaseShow.allCases.map(ListMenu.Entry.show))
        XCTAssertEqual(menu.groups[2].entries.map(\.symbol), ["list.bullet", "square.grid.2x2"])
    }

    func testOtherListsHaveOnlySortAndView() {
        for list in [ListID.artists, .tracks, .playlists] {
            let menu = ListMenu(list: list)
            XCTAssertEqual(menu.groups.map(\.title), ["Sort", "View"])
            XCTAssertEqual(menu.groups[0].entries, list.sorts.map(ListMenu.Entry.sort))
            XCTAssertEqual(menu.groups[1].entries, [.view(.rows), .view(.tiles)])
        }
        XCTAssertEqual(ListMenu(list: .artists).groups[0].entries.first, .sort(.aToZ))
    }

    func testReleaseFiltersKeepSortedOrder() {
        let downloaded = release("downloaded", date: 100)
        let partly = release("partly", date: 300)
        let privateRelease = release("private", date: 200, isPrivate: true)
        let releases = [downloaded, partly, privateRelease]
        let state: (LibraryRelease) -> LibraryItemState = { release in
            switch release.id {
            case downloaded.id: .downloaded
            case partly.id: .partly(downloaded: 1, of: 2)
            default: .inLibrary
            }
        }
        for sort in ListSort.allCases {
            let sorted = ListOrder.sorted(releases, by: sort)
            XCTAssertEqual(LibraryPresentation.releases(sorted, show: .all, state: state), sorted)
            XCTAssertEqual(LibraryPresentation.releases(sorted, show: .downloadedOnly, state: state),
                           sorted.filter { $0.id != privateRelease.id })
            XCTAssertEqual(LibraryPresentation.releases(sorted, show: .privateOnly, state: state), [privateRelease])
        }
    }

    func testDownloadedFilterExcludesEveryOtherState() {
        let row = release("release", date: 100)
        for state in [LibraryItemState.notInLibrary, .inLibrary, .queued, .downloading(fraction: 0.5), .failed] {
            XCTAssertTrue(LibraryPresentation.releases([row], show: .downloadedOnly, state: { _ in state }).isEmpty)
        }
        XCTAssertTrue(LibraryPresentation.releases([row], show: .privateOnly, state: { _ in .downloaded }).isEmpty)
        XCTAssertTrue(LibraryPresentation.releases([], show: .all, state: { _ in .inLibrary }).isEmpty)
    }

    func testAddedReleaseHiddenByFilterResetsToAll() {
        XCTAssertEqual(LibraryPresentation.show(.downloadedOnly, keeping: "new", shownIDs: ["old"]), .all)
        XCTAssertEqual(LibraryPresentation.show(.privateOnly, keeping: "new", shownIDs: ["new"]), .privateOnly)
        XCTAssertEqual(LibraryPresentation.show(.downloadedOnly, keeping: nil, shownIDs: []), .downloadedOnly)
    }

    private func release(_ id: String, date: TimeInterval, isPrivate: Bool = false) -> LibraryRelease {
        LibraryRelease(group: .music, feedGuid: id, title: id, artist: "Artist", typeWord: "Album",
                       releaseDate: Date(timeIntervalSince1970: date), tracks: [],
                       source: isPrivate ? #"{"privateFeed":{"_0":{"url":"https://example.com/private"}}}"# : nil)
    }
}
