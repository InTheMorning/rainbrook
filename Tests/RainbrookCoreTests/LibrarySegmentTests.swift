import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class LibrarySegmentTests: XCTestCase {
    func testLibrarySegmentOrder() {
        let model = MusicIndexFFI.LibraryModel()
        XCTAssertEqual(model.view(language: "en").lists.segments, [.new, .artists, .releases, .tracks, .playlists, .podcasts])
    }

    func testNewSegmentTitle() {
        XCTAssertEqual(LibraryPresentation.newSegmentTitle(count: 0), "New")
        XCTAssertEqual(LibraryPresentation.newSegmentTitle(count: 4), "New 4")
    }

    func testSegmentsFitAtFullWidthBoundary() {
        let labelWidths: [Double] = [20, 40, 30]
        let requiredWidth = (40 + 2 * ColorTokens.segmentedMinimumLabelSpace) * 3
        XCTAssertTrue(LibraryPresentation.segmentsFit(labelWidths: labelWidths, rowWidth: requiredWidth))
        XCTAssertFalse(LibraryPresentation.segmentsFit(labelWidths: labelWidths, rowWidth: requiredWidth - 1))
        XCTAssertTrue(LibraryPresentation.segmentsFit(labelWidths: [], rowWidth: 0))
    }

    func testSixLibraryLabelsDoNotFitIn370Points() {
        let labelWidths: [Double] = [30, 52, 64, 48, 62, 70]
        XCTAssertFalse(LibraryPresentation.segmentsFit(labelWidths: labelWidths, rowWidth: 370))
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
