import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryReleaseFilterTests: XCTestCase {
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
            XCTAssertEqual(LibraryPresentation.releases(sorted, show: .allReleases, state: state), sorted)
            XCTAssertEqual(LibraryPresentation.releases(sorted, show: .downloadedOnly, state: state),
                           sorted.filter { $0.id != privateRelease.id })
            XCTAssertEqual(LibraryPresentation.releases(sorted, show: .privateFeedsOnly, state: state), [privateRelease])
        }
    }

    func testDownloadedFilterExcludesEveryOtherState() {
        let row = release("release", date: 100)
        for state in [LibraryItemState.notInLibrary, .inLibrary, .queued, .downloading(fraction: 0.5), .failed] {
            XCTAssertTrue(LibraryPresentation.releases([row], show: .downloadedOnly, state: { _ in state }).isEmpty)
        }
        XCTAssertTrue(LibraryPresentation.releases([row], show: .privateFeedsOnly, state: { _ in .downloaded }).isEmpty)
        XCTAssertTrue(LibraryPresentation.releases([], show: .allReleases, state: { _ in .inLibrary }).isEmpty)
    }

    func testAddedReleaseHiddenByFilterResetsToAll() {
        XCTAssertEqual(LibraryPresentation.show(.downloadedOnly, keeping: "new", shownIDs: ["old"]), .allReleases)
        XCTAssertEqual(LibraryPresentation.show(.privateFeedsOnly, keeping: "new", shownIDs: ["new"]), .privateFeedsOnly)
        XCTAssertEqual(LibraryPresentation.show(.downloadedOnly, keeping: nil, shownIDs: []), .downloadedOnly)
    }

    private func release(_ id: String, date: TimeInterval, isPrivate: Bool = false) -> LibraryRelease {
        LibraryRelease(group: .music, feedGuid: id, title: id, artist: "Artist", typeWord: "Album",
                       releaseDate: Date(timeIntervalSince1970: date), tracks: [],
                       source: isPrivate ? #"{"privateFeed":{"_0":{"url":"https://example.com/private"}}}"# : nil)
    }
}
