import XCTest
@testable import RainbrookCore

final class LibraryItemStateTests: XCTestCase {
    func testSevenStatesGiveSymbols() {
        let cases: [(LibraryItemState, String?)] = [
            (.notInLibrary, "plus"),
            (.inLibrary, "checkmark"),
            (.queued, "circle.dashed"),
            (.downloading(fraction: 0.396), nil),
            (.partly(downloaded: 2, of: 3), nil),
            (.downloaded, "arrow.down"),
            (.failed, "exclamationmark")
        ]
        for (state, symbol) in cases { XCTAssertEqual(state.symbol, symbol) }
    }
}
