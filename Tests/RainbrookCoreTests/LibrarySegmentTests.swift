import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class LibrarySegmentTests: XCTestCase {
    func testLibrarySegmentOrder() {
        let model = MusicIndexFFI.LibraryModel()
        XCTAssertEqual(model.view().lists.segments, [.artists, .releases, .tracks, .playlists, .podcasts])
    }

    func testLibrarySegmentWidthsAt375And402Points() {
        let labelWidths: [Double] = [48, 61, 45, 56, 65]
        let horizontalInsets = 2 * (16 + ColorTokens.segmentedTrackSpace)
        XCTAssertFalse(LibraryPresentation.segmentsFit(labelWidths: labelWidths, rowWidth: 375 - horizontalInsets))
        XCTAssertTrue(LibraryPresentation.segmentsFit(labelWidths: labelWidths, rowWidth: 402 - horizontalInsets))
    }
}
