import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class LibrarySegmentTests: XCTestCase {
    func testLibrarySegmentOrder() {
        let model = MusicIndexFFI.LibraryModel()
        XCTAssertEqual(model.view(language: "en").lists.segments, [.new, .artists, .releases, .tracks, .playlists, .podcasts])
    }

    func testFirstSegmentIsNilBeforeLoad() {
        XCTAssertNil(MusicIndexFFI.LibraryModel().firstSegment())
    }

    func testFirstSegmentIsArtistsWithNoNewRowAndStays() throws {
        let model = MusicIndexFFI.LibraryModel()
        XCTAssertNil(model.firstSegment())
        _ = try model.update(event: .load(library: nil, follows: nil))
        XCTAssertEqual(model.view(language: "en").lists.new.count, 0)
        XCTAssertEqual(model.firstSegment(), .artists)

        try loadNewItems(model)
        XCTAssertGreaterThan(model.view(language: "en").lists.new.count, 0)
        XCTAssertEqual(model.firstSegment(), .artists)
    }

    func testFirstSegmentIsNewWithOneNewRowAndStays() throws {
        let model = MusicIndexFFI.LibraryModel()
        try loadNewItems(model)
        try markHeard(model, rows: 1)
        XCTAssertEqual(model.view(language: "en").lists.new.count, 1)
        XCTAssertEqual(model.firstSegment(), .new)

        try markHeard(model, rows: 1)
        XCTAssertEqual(model.view(language: "en").lists.new.count, 0)
        XCTAssertEqual(model.firstSegment(), .new)
    }

    /// Loads the Library and the follows of the UI test data with New rows.
    private func loadNewItems(_ model: MusicIndexFFI.LibraryModel) throws {
        let source = MusicIndexFFI.LibraryModel()
        _ = try source.update(event: .load(library: nil, follows: nil))
        var library: Data?
        for release in UITestLaunchData.newItemReleases {
            for case .saveLibrary(let bytes) in try source.update(event: .addRelease(release: release)) { library = bytes }
        }
        let follows = try UITestLaunchData.newItemsFollows(now: Int64(Date().timeIntervalSince1970))
        _ = try model.update(event: .load(library: XCTUnwrap(library), follows: follows))
    }

    private func markHeard(_ model: MusicIndexFFI.LibraryModel, rows count: Int) throws {
        let rows = model.view(language: "en").lists.new.sections.flatMap(\.rows)
        for row in rows.prefix(count) { _ = try model.update(event: .markHeard(rowId: row.id)) }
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
