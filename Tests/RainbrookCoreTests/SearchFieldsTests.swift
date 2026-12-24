import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class SearchFieldsTests: XCTestCase {
    private let options = SearchPlanOptions(
        sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true
    )

    func testAbsentLibraryAndExamples() {
        // An empty term gives no row (musicindex ADR 0118 R-QUERY-7 item 4), so each first letter gives its fields.
        let tokens = "abcdefghijklmnopqrstuvwxyz".flatMap { letter in
            SearchFields(text: String(letter), cursor: 1, options: options).rows.compactMap { row -> String? in
                if case let .field(field) = row { field.token } else { nil }
            }
        }
        XCTAssertFalse(tokens.isEmpty)
        XCTAssertTrue(Set(tokens).isDisjoint(with: ["is:", "playlist:", "has:", "in:"]))
        XCTAssertEqual(SearchFields.examples(options: options), exampleQueries(options: options))
    }

    func testNameChoiceUsesBindingEditAndUTF16Cursor() throws {
        let text = "é 🖖 artist:Be"
        var fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
        let rows = [ArtistNameListRow(isExplicit: true, id: "name:bea", name: "Béa Two", feedGuid: nil, imageUrl: nil)]
        fields.setNames(library: [], node: rows)
        XCTAssertEqual(fields.rows.last, .name(SearchNameRow(id: "name:bea", name: "Béa Two", source: .node, isExplicit: true)))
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
        XCTAssertFalse(fields.panelHasContent(namesLine: nil))
        XCTAssertTrue(fields.panelHasContent(namesLine: "A line"))
    }

    /// musicindex ADR 0118 R-QUERY-7 item 4: a term with no letters gives no row and no panel.
    func testATermWithNoLettersGivesNoPanel() {
        for text in ["", " ", "foo ", "artist:abba "] {
            let fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
            XCTAssertTrue(fields.rows.isEmpty, "The text '\(text)' gives rows.")
            XCTAssertFalse(fields.panelHasContent(namesLine: nil), "The text '\(text)' opens the panel.")
        }
    }

    func testTheStartOfAFieldNameGivesItsRow() {
        for text in ["art", "foo art"] {
            let fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
            let tokens = fields.rows.map { if case let .field(field) = $0 { field.token } else { "" } }
            XCTAssertEqual(tokens, ["artist:"])
            XCTAssertTrue(fields.panelHasContent(namesLine: nil))
        }
    }

    func testAFieldWithNoTypedValueKeepsItsValueRowsAndNameRows() {
        let kind = SearchFields(text: "kind:", cursor: 5, options: options)
        let words = kind.rows.map { if case let .value(_, value) = $0 { value.word } else { "" } }
        XCTAssertTrue(words.contains("single"))
        XCTAssertFalse(words.contains(""))
        XCTAssertTrue(kind.panelHasContent(namesLine: nil))

        var artist = SearchFields(text: "artist:", cursor: 7, options: options)
        artist.setNames(library: [], node: [ArtistNameListRow(isExplicit: false, id: "name:bea", name: "Béa", feedGuid: nil, imageUrl: nil)])
        XCTAssertEqual(artist.rows, [.name(SearchNameRow(id: "name:bea", name: "Béa", source: .node, isExplicit: false))])
        XCTAssertTrue(artist.panelHasContent(namesLine: nil))
    }

    func testAFieldErrorShowsThePanel() {
        let text = "after:zzz"
        let fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
        XCTAssertTrue(fields.rows.isEmpty)
        XCTAssertNotNil(fields.error)
        XCTAssertTrue(fields.panelHasContent(namesLine: nil))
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
