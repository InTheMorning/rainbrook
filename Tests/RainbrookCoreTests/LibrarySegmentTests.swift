import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class LibrarySegmentTests: XCTestCase {
    func testLibrarySegmentOrder() {
        let model = MusicIndexFFI.LibraryModel()
        XCTAssertEqual(model.view().lists.segments, [.artists, .releases, .tracks, .playlists, .podcasts])
    }

    func testLibrarySegmentsFitAtDefaultTextSizeAt375And402Points() {
        let labelWidths: [Double] = [52, 64, 48, 62, 70]
        XCTAssertTrue(LibraryPresentation.segmentsFit(
            labelWidths: labelWidths,
            rowWidth: rowWidth(forScreenWidth: 375)
        ))
        XCTAssertTrue(LibraryPresentation.segmentsFit(
            labelWidths: labelWidths,
            rowWidth: rowWidth(forScreenWidth: 402)
        ))
    }

    func testLibrarySegmentsDoNotFitAtLargeAccessibilitySizeAt375And402Points() {
        let labelWidths: [Double] = [52, 64, 48, 62, 70].map { $0 * 2 }
        XCTAssertFalse(LibraryPresentation.segmentsFit(
            labelWidths: labelWidths,
            rowWidth: rowWidth(forScreenWidth: 375)
        ))
        XCTAssertFalse(LibraryPresentation.segmentsFit(
            labelWidths: labelWidths,
            rowWidth: rowWidth(forScreenWidth: 402)
        ))
    }

    private func rowWidth(forScreenWidth screenWidth: Double) -> Double {
        screenWidth - 2 * 16 - 2 * ColorTokens.segmentedTrackSpace
    }
}
