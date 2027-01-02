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

    /// ADR 0044 item 17 and musicindex ADR 0171 R-QUEUESELECT-1 item 6.
    func testARowThatLeavesTheListLeavesTheSelection() {
        var selection = ListSelection()
        selection.start()
        selection.toggleAll(selectable: ["A", "B"])
        selection.keep(["B", "C"])
        XCTAssertEqual(selection.selected, ["B"])
        XCTAssertTrue(selection.isActive)
    }

    func testToggleAllSelectsAndClearsOnlySelectableRows() {
        var selection = ListSelection()
        let selectable: Set<String> = ["A", "B"]
        selection.start()
        XCTAssertEqual(selection.toggleAllTitle(selectable: selectable), "Select all")
        selection.toggle("A", selectable: selectable)
        selection.toggleAll(selectable: selectable)
        XCTAssertEqual(selection.selected, selectable)
        XCTAssertEqual(selection.toggleAllTitle(selectable: selectable), "Clear Selection")
        selection.toggleAll(selectable: selectable)
        XCTAssertTrue(selection.selected.isEmpty)
        XCTAssertEqual(selection.toggleAllTitle(selectable: selectable), "Select all")
        XCTAssertEqual(selection.toggleAllTitle(selectable: []), "Select all")
        selection.toggleAll(selectable: [])
        XCTAssertTrue(selection.selected.isEmpty)
    }
}
