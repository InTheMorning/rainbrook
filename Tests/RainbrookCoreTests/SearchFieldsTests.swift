import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class SearchFieldsTests: XCTestCase {
    private let options = SearchPlanOptions(
        sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true
    )

    func testAbsentLibraryAndExamples() {
        let fields = SearchFields(text: "", cursor: 0, options: options)
        let tokens = fields.rows.compactMap { row -> String? in
            if case let .field(field) = row { field.token } else { nil }
        }
        XCTAssertFalse(tokens.isEmpty)
        XCTAssertTrue(Set(tokens).isDisjoint(with: ["is:", "playlist:", "has:", "in:"]))
        XCTAssertEqual(SearchFields.examples(options: options), exampleQueries(options: options))
    }

    func testNameChoiceUsesBindingEditAndUTF16Cursor() throws {
        let text = "é 🖖 artist:Be"
        var fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
        let rows = [ArtistNameListRow(id: "name:bea", name: "Béa Two", feedGuid: nil, imageUrl: nil)]
        fields.setNames(library: [], node: rows)
        XCTAssertEqual(fields.rows.last, .name(SearchNameRow(id: "name:bea", name: "Béa Two", source: .node)))
        let row = try XCTUnwrap(fields.rows.last)
        XCTAssertEqual(row.choice, .name(name: "Béa Two"))
        let edit = try XCTUnwrap(applyFieldRow(
            text: text, cursor: UInt32(text.utf16.count), choice: row.choice
        ))
        XCTAssertEqual(edit.text, "é 🖖 artist:\"Béa Two\" ")
        XCTAssertEqual(edit.cursor, UInt32(edit.text.utf16.count))
        XCTAssertNotEqual(Int(edit.cursor), edit.text.count)
        fields.setNames(library: [], node: [])
        XCTAssertFalse(fields.rows.contains { if case .name = $0 { true } else { false } })
    }

    func testPanelHasNoContentAfterACompleteArgument() {
        let text = "duration:3m..5m -title:remix"
        let fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
        XCTAssertTrue(fields.rows.isEmpty)
        XCTAssertNil(fields.error)
        XCTAssertFalse(fields.panelHasContent(text: text, namesLine: nil, options: options))
        XCTAssertTrue(fields.panelHasContent(text: text, namesLine: "A line", options: options))
    }

    func testPanelHasContentForAnEmptyTextAndForRows() {
        let empty = SearchFields(text: " ", cursor: 1, options: options)
        XCTAssertTrue(empty.panelHasContent(text: " ", namesLine: nil, options: options))
        let text = "dur"
        let fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
        XCTAssertFalse(fields.rows.isEmpty)
        XCTAssertTrue(fields.panelHasContent(text: text, namesLine: nil, options: options))
    }

    /// musicindex ADR 0049 R-QUERY-1: the iOS keyboard writes curved quotes, and the parser reads only straight quotes.
    func testCurvedQuotesReachTheParserAsStraightQuotes() {
        let text = "artist:\u{201C}The Band\u{201D} é 🖖 don\u{2019}t \u{201E}x\u{201F}"
        let straight = SearchFields.straightQuotes(text)
        XCTAssertEqual(straight, "artist:\"The Band\" é 🖖 don\u{2019}t \"x\"")
        XCTAssertEqual(straight.utf16.count, text.utf16.count)
    }

    /// musicindex ADR 0118 R-QUERY-11 item 3: a tap writes the example and selects the placeholder.
    func testTapOnATextFieldSelectsItsPlaceholder() throws {
        let text = "é 🖖 arti"
        let fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
        let row = try XCTUnwrap(fields.rows.first { if case let .field(field) = $0 { field.token == "artist:" } else { false } })
        let edit = try XCTUnwrap(fields.edit(for: row, text: text, cursor: text.utf16.count))
        XCTAssertEqual(edit.text, "é 🖖 artist:\"artist name\"")
        let selection = try XCTUnwrap(edit.selection)
        XCTAssertEqual((edit.text as NSString).substring(with: NSRange(selection)), "artist name")
    }

    func testTapOnAFieldWithNoPlaceholderWritesTheFieldName() throws {
        let fields = SearchFields(text: "dur", cursor: 3, options: options)
        let row = try XCTUnwrap(fields.rows.first)
        XCTAssertEqual(fields.edit(for: row, text: "dur", cursor: 3), SearchFields.Edit(text: "duration:", selection: nil))
    }
}
