import XCTest
@testable import RainbrookCore

final class LibraryItemStateTests: XCTestCase {
    func testSevenStatesGiveSymbolColorTapAndWord() {
        let cases: [(LibraryItemState, String?, LibraryItemState.ColorRole, LibraryItemState.Tap, String, String)] = [
            (.notInLibrary, "plus.circle", .secondary, .addToLibrary, "Not in Library", "Add to Library"),
            (.inLibrary, "checkmark.circle", .accent, .more, "In Library", "In Library"),
            (.queued, "circle.dashed", .accent, .stopDownload, "Queued", "Queued"),
            (.downloading(fraction: 0.396), nil, .accent, .stopDownload, "Downloading, 40 percent", "Downloading"),
            (.partly(downloaded: 2, of: 3), nil, .accent, .more, "2 of 3 downloaded", "Partly downloaded"),
            (.downloaded, "arrow.down.circle.fill", .accent, .more, "Downloaded", "Downloaded"),
            (.failed, "exclamationmark.circle", .warning, .retryDownload, "Download failed", "Download failed")
        ]
        for (state, symbol, color, tap, word, pageWord) in cases {
            XCTAssertEqual(state.symbol, symbol)
            XCTAssertEqual(state.colorRole, color)
            XCTAssertEqual(state.tap, tap)
            XCTAssertEqual(state.word, word)
            XCTAssertEqual(state.pageWord, pageWord)
        }
    }

    func testTrackUsesJobThenFileThenLibrary() {
        for inLibrary in [false, true] {
            for hasFile in [false, true] {
                XCTAssertEqual(LibraryItemState.track(inLibrary: inLibrary, hasFile: hasFile, job: .queued, fraction: nil), .queued)
                XCTAssertEqual(LibraryItemState.track(inLibrary: inLibrary, hasFile: hasFile, job: .running, fraction: nil),
                               .downloading(fraction: 0))
                XCTAssertEqual(LibraryItemState.track(inLibrary: inLibrary, hasFile: hasFile, job: .running, fraction: 0.4),
                               .downloading(fraction: 0.4))
                XCTAssertEqual(LibraryItemState.track(inLibrary: inLibrary, hasFile: hasFile, job: .failed, fraction: nil), .failed)
                XCTAssertEqual(LibraryItemState.track(inLibrary: inLibrary, hasFile: hasFile, job: nil, fraction: nil),
                               hasFile ? .downloaded : (inLibrary ? .inLibrary : .notInLibrary))
            }
        }
    }

    func testReleasePrecedenceAndCombinedProgress() {
        let tracks: [LibraryItemState] = [.downloaded, .downloading(fraction: 0.4), .downloading(fraction: 0.6), .queued, .failed]
        XCTAssertEqual(LibraryItemState.release(inLibrary: true, tracks: tracks), .downloading(fraction: 0.4))
        XCTAssertEqual(LibraryItemState.release(inLibrary: true, tracks: [.downloaded, .queued, .failed]), .queued)
        XCTAssertEqual(LibraryItemState.release(inLibrary: true, tracks: [.downloaded, .failed, .inLibrary]), .failed)
        XCTAssertEqual(LibraryItemState.release(inLibrary: true, tracks: [.downloaded, .downloaded]), .downloaded)
        XCTAssertEqual(LibraryItemState.release(inLibrary: true, tracks: [.downloaded, .inLibrary, .downloaded]),
                       .partly(downloaded: 2, of: 3))
        for inLibrary in [false, true] {
            for tracks: [LibraryItemState] in [[], [.notInLibrary, .inLibrary]] {
                XCTAssertEqual(LibraryItemState.release(inLibrary: inLibrary, tracks: tracks), inLibrary ? .inLibrary : .notInLibrary)
            }
        }
    }

    func testProgressBoundsKeepWordsAndReleaseFractionsValid() {
        for fraction in [-1.0, Double.nan, .infinity] {
            XCTAssertEqual(LibraryItemState.track(inLibrary: true, hasFile: false, job: .running, fraction: fraction),
                           .downloading(fraction: 0))
            XCTAssertEqual(LibraryItemState.downloading(fraction: fraction).word, "Downloading, 0 percent")
        }
        XCTAssertEqual(LibraryItemState.downloading(fraction: 2).word, "Downloading, 100 percent")
        XCTAssertEqual(LibraryItemState.release(inLibrary: true, tracks: [.downloaded, .downloading(fraction: 2)]),
                       .downloading(fraction: 1))
    }
}
