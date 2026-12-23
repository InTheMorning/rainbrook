import Foundation
import MusicIndexFFI

/// ADR 0042 items 11 and 17: the binding gives the rows and the UTF-16 edit range.
public struct SearchFields: Sendable {
    public enum Row: Equatable, Sendable {
        case field(SearchField)
        case value(token: String, value: SearchFixedValue)
        case name(SearchNameRow)

        public var choice: SearchFieldChoice {
            switch self {
            case let .field(field): .row(row: .field(field: field))
            case let .value(token, value): .row(row: .value(token: token, value: value))
            case let .name(row): .name(name: row.name)
            }
        }
    }

    public let list: SearchFieldList
    public private(set) var rows: [Row]

    public init(text: String, cursor: Int, options: SearchPlanOptions) {
        list = fieldListRows(
            text: text, cursor: UInt32(clamping: cursor), library: .absent, options: options
        )
        // musicindex ADR 0118 R-QUERY-7 item 4: a term with no letters gives no field row. The crate gives each field for it.
        let hasEmptyTerm = list.edit.map { $0.start == $0.end } ?? false
        rows = list.rows.compactMap {
            switch $0 {
            case let .field(field): hasEmptyTerm ? nil : .field(field)
            case let .value(token, value): .value(token: token, value: value)
            }
        }
    }

    public var error: String? { list.error }

    /// The phrase rule of the query text reads only the straight double quote (musicindex ADR 0049 R-QUERY-1). The iOS
    /// keyboard writes curved quotes. Each replacement keeps the UTF-16 offsets.
    public static func straightQuotes(_ text: String) -> String {
        String(text.map { "\u{201C}\u{201D}\u{201E}\u{201F}".contains($0) ? "\"" : $0 })
    }

    /// The text after a tap on a row.
    public struct Edit: Equatable, Sendable {
        public let text: String
        /// The UTF-16 range of the placeholder that the field selects. With no range, the cursor goes to the end.
        public let selection: Range<Int>?

        init(text: String, selection: Range<Int>?) {
            self.text = text
            self.selection = selection
        }
    }

    /// A row of a text field writes its example and selects the placeholder. The text runs no search (musicindex
    /// ADR 0118 R-QUERY-11 item 3).
    public func edit(for row: Row, text: String, cursor: Int) -> Edit? {
        if case let .field(field) = row, let placeholder = field.placeholder, let range = list.edit,
           let found = field.example.range(of: placeholder) {
            let units = Array(text.utf16)
            guard range.start <= range.end, Int(range.end) <= units.count else { return nil }
            let start = Int(range.start) + field.example[..<found.lowerBound].utf16.count
            let edited = units[..<Int(range.start)] + Array(field.example.utf16) + units[Int(range.end)...]
            return Edit(text: String(decoding: edited, as: UTF16.self), selection: start..<(start + placeholder.utf16.count))
        }
        return applyFieldRow(text: text, cursor: UInt32(clamping: cursor), choice: row.choice)
            .map { Edit(text: $0.text, selection: nil) }
    }

    /// The Library names come first. A Library name and an equal node name stay two rows, because each row states its
    /// source (musicindex ADR 0112 R-QUERY-19 item 2).
    public mutating func setNames(library: [LibraryNameRow], node: [ArtistNameListRow]) {
        rows = rows.filter { if case .name = $0 { false } else { true } }
        rows += library.map { .name(SearchNameRow(id: $0.id, name: $0.name, source: .library)) }
        rows += node.map { .name(SearchNameRow(id: $0.id, name: $0.name, source: .node)) }
    }

    public static func examples(options: SearchPlanOptions) -> [String] {
        exampleQueries(options: options)
    }

    /// The field panel shows only when it has a names line, a row, a names failure or an error
    /// (musicindex ADR 0118 R-QUERY-7 item 4, ADR 0042 item 12).
    /// A panel with no content drew a narrow strip of material above the keyboard.
    public func panelHasContent(namesLine: String?, namesFailure: String? = nil) -> Bool {
        namesLine != nil || !rows.isEmpty || namesFailure != nil || error != nil
    }
}
