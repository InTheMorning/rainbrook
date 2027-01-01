import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class LibraryItemStateTests: XCTestCase {
    func testSevenStatesGiveSymbols() {
        let cases: [(LibraryItemState, String?)] = [
            (.notInLibrary, "plus"),
            (.inLibrary, "square.stack.fill"),
            (.queued, "circle.dashed"),
            (.downloading(fraction: 0.396), nil),
            (.partly(downloaded: 2, of: 3), nil),
            (.downloaded, "arrow.down"),
            (.failed, "exclamationmark")
        ]
        for (state, symbol) in cases { XCTAssertEqual(state.symbol, symbol) }
    }

    func testLibraryListsOmitOnlyTheSavedStateIcon() {
        let saved = LibraryItemState.inLibrary
        let hidden = saved.rowIconState(isLibraryList: true)
        XCTAssertNil(hidden)
        XCTAssertNil(hidden.map { libraryItemTap(state: $0) })
        XCTAssertNil(hidden.map { libraryItemWord(state: $0, language: "en") })

        let shown = saved.rowIconState(isLibraryList: false)
        XCTAssertEqual(shown?.symbol, "square.stack.fill")
        XCTAssertEqual(shown.map { libraryItemTap(state: $0) }, .more)
        XCTAssertEqual(shown.map { libraryItemWord(state: $0, language: "en") }, "In Library")

        let otherStates: [LibraryItemState] = [
            .notInLibrary, .queued, .downloading(fraction: 0.5), .partly(downloaded: 2, of: 3),
            .downloaded, .failed
        ]
        for state in otherStates {
            XCTAssertEqual(state.rowIconState(isLibraryList: true), state)
            XCTAssertEqual(state.rowIconState(isLibraryList: false), state)
        }
    }
}
