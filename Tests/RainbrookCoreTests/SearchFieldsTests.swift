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

    func testFieldAndValueEditsUseUTF16Offsets() throws {
        let before = "é 🖖 "
        let fieldText = before + "ki title:later"
        let fields = SearchFields(text: fieldText, cursor: (before + "ki").utf16.count, options: options)
        let field = try XCTUnwrap(fields.rows.first { if case let .field(field) = $0 { field.token == "kind:" } else { false } })
        let edit = try XCTUnwrap(fields.apply(row: field, to: fieldText))
        XCTAssertEqual(edit.text, before + "kind: title:later")
        XCTAssertEqual(edit.cursor, (before + "kind:").utf16.count)

        let valueText = before + "kind:si"
        let values = SearchFields(text: valueText, cursor: valueText.utf16.count, options: options)
        let value = try XCTUnwrap(values.rows.first { if case let .value(_, value) = $0 { value.word == "single" } else { false } })
        let valueEdit = try XCTUnwrap(values.apply(row: value, to: valueText))
        XCTAssertEqual(valueEdit.text, before + "kind:single ")
        XCTAssertEqual(valueEdit.cursor, (before + "kind:single ").utf16.count)
        XCTAssertNil(values.apply(row: value, to: ""))
    }

    func testArtistNamesKeepTheCrateRowsAndApplyTheEdit() throws {
        let text = "é 🖖 artist:Be"
        var fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
        let rows = [ArtistNameListRow(id: "name:bea", name: "Béa", feedGuid: nil, imageUrl: nil)]
        fields.setNames(rows)
        XCTAssertEqual(fields.rows.last, .name("Béa"))
        let edit = try XCTUnwrap(fields.apply(row: .name("Béa"), to: text))
        XCTAssertEqual(edit.text, "é 🖖 artist:Béa ")
        XCTAssertEqual(edit.cursor, edit.text.utf16.count)
        fields.setNames([])
        XCTAssertFalse(fields.rows.contains { if case .name = $0 { true } else { false } })
    }
}
