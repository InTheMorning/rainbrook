import Foundation
import MusicIndexFFI

/// ADR 0042 items 11 and 17: the binding gives the rows and the UTF-16 edit range.
public struct SearchFields: Sendable {
    public enum Row: Equatable, Sendable {
        case field(SearchField)
        case value(token: String, value: SearchFixedValue)
        case name(String)

        public var choice: SearchFieldChoice {
            switch self {
            case let .field(field): .row(row: .field(field: field))
            case let .value(token, value): .row(row: .value(token: token, value: value))
            case let .name(name): .name(name: name)
            }
        }
    }

    public let list: SearchFieldList
    public private(set) var rows: [Row]

    public init(text: String, cursor: Int, options: SearchPlanOptions) {
        list = fieldListRows(
            text: text, cursor: UInt32(clamping: cursor), library: .absent, options: options
        )
        rows = list.rows.map {
            switch $0 {
            case let .field(field): .field(field)
            case let .value(token, value): .value(token: token, value: value)
            }
        }
    }

    public var error: String? { list.error }

    public mutating func setNames(_ names: [ArtistNameListRow]) {
        rows = rows.filter { if case .name = $0 { false } else { true } }
        rows += names.map { .name($0.name) }
    }

    public static func examples(options: SearchPlanOptions) -> [String] {
        exampleQueries(options: options)
    }

    /// The field panel shows only when it has examples, a names line, a row or an error. A panel with no content
    /// drew a narrow strip of material above the keyboard.
    public func panelHasContent(text: String, namesLine: String?, options: SearchPlanOptions) -> Bool {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return !Self.examples(options: options).isEmpty
        }
        return namesLine != nil || !rows.isEmpty || error != nil
    }
}
