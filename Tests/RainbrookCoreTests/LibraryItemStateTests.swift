import XCTest
@testable import RainbrookCore

final class LibraryItemStateTests: XCTestCase {
    func testSevenStatesGiveSymbols() {
        let cases: [(LibraryItemState, String?)] = [
            (.notInLibrary, "plus.circle"),
            (.inLibrary, "checkmark.circle"),
            (.queued, "circle.dashed"),
            (.downloading(fraction: 0.396), nil),
            (.partly(downloaded: 2, of: 3), nil),
            (.downloaded, "arrow.down.circle.fill"),
            (.failed, "exclamationmark.circle")
        ]
        for (state, symbol) in cases { XCTAssertEqual(state.symbol, symbol) }
    }
}
