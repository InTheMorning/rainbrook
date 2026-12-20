import RainbrookCore
import XCTest

final class TrackRowActionTests: XCTestCase {
    func testMoreActionMapping() {
        XCTAssertEqual(MoreAction(.playNext), .playNext)
        XCTAssertEqual(MoreAction(.addToQueue), .addToQueue)
        XCTAssertEqual(MoreAction(.addToPlaylist), .addToPlaylist)
        XCTAssertEqual(MoreAction(.addToLibrary), .addToLibrary)
        XCTAssertEqual(MoreAction(.removeFromLibrary), .removeFromLibrary)
        XCTAssertEqual(MoreAction(.download), .download)
        XCTAssertEqual(MoreAction(.removeDownload), .removeDownload)
        XCTAssertEqual(MoreAction(.removeFromPlaylist), .removeFromPlaylist)
        XCTAssertNil(MoreAction(.copyRssUrl))
        XCTAssertNil(MoreAction(.removeFromUpNext))
    }
}
