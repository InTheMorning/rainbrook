import XCTest
@testable import RainbrookCore

final class ListSelectionTests: XCTestCase {
    func testSelectionExcludesUnselectableRowsAndEndsEmpty() {
        var selection = ListSelection()
        let selectable: Set<String> = ["A", "B"]
        XCTAssertFalse(selection.isActive)
        selection.toggle("A", selectable: selectable)
        XCTAssertTrue(selection.selected.isEmpty)
        selection.start()
        XCTAssertTrue(selection.isActive)
        selection.toggle("gray", selectable: selectable)
        XCTAssertTrue(selection.selected.isEmpty)
        selection.toggle("A", selectable: selectable)
        XCTAssertEqual(selection.selected, ["A"])
        selection.toggle("A", selectable: selectable)
        XCTAssertTrue(selection.selected.isEmpty)
        selection.toggle("B", selectable: selectable)
        selection.end()
        XCTAssertFalse(selection.isActive)
        XCTAssertTrue(selection.selected.isEmpty)
    }

    func testToggleAllSelectsAndClearsOnlySelectableRows() {
        var selection = ListSelection()
        let selectable: Set<String> = ["A", "B"]
        selection.start()
        XCTAssertEqual(selection.toggleAllTitle(selectable: selectable), "Select all")
        selection.toggle("A", selectable: selectable)
        selection.toggleAll(selectable: selectable)
        XCTAssertEqual(selection.selected, selectable)
        XCTAssertEqual(selection.toggleAllTitle(selectable: selectable), "Clear")
        selection.toggleAll(selectable: selectable)
        XCTAssertTrue(selection.selected.isEmpty)
        XCTAssertEqual(selection.toggleAllTitle(selectable: selectable), "Select all")
        XCTAssertEqual(selection.toggleAllTitle(selectable: []), "Select all")
        selection.toggleAll(selectable: [])
        XCTAssertTrue(selection.selected.isEmpty)
    }
}
