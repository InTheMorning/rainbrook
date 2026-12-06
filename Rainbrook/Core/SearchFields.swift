import Foundation
import MusicIndexFFI

/// ADR 0042 items 11 and 17: the binding gives the rows and the UTF-16 edit range.
public struct SearchFields: Sendable {
    public enum Row: Equatable, Sendable {
        case field(SearchField)
        case value(token: String, value: SearchFixedValue)
        case name(String)
    }

    public struct Edit: Equatable, Sendable {
        public let text: String
        public let cursor: Int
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

    /// ADR 0042 §Open Points: only artist names have a recorded source.
    public mutating func readNames(client: MusicIndexClient, now: Double) async throws {
        guard let names = list.names, names.token == "artist:" else { return }
        let prefix = sortKey(text: names.prefix)
        let page: MusicIndexPage<ArtistNameRow> = try await client.page(
            .artistNames(from: orderKey(text: names.prefix)), cursor: nil, now: now
        )
        guard !Task.isCancelled else { return }
        rows = rows.filter { if case .name = $0 { false } else { true } }
        rows += page.rows.filter { $0.sortName.hasPrefix(prefix) }.prefix(8).map { .name($0.name) }
    }

    public func apply(row: Row, to text: String) -> Edit? {
        guard let edit = list.edit else { return nil }
        let range = NSRange(location: Int(edit.start), length: Int(edit.end) - Int(edit.start))
        guard let swiftRange = Range(range, in: text) else { return nil }
        let replacement: String
        // ADR 0042 item 17: the binding range for a value excludes the field token.
        switch row {
        case let .field(field): replacement = field.token
        case let .value(_, value): replacement = value.word + " "
        case let .name(name):
            let escaped = name.replacingOccurrences(of: "\\", with: "\\\\")
                .replacingOccurrences(of: "\"", with: "\\\"")
            let quoted = name.contains(where: { $0.isWhitespace }) || name.contains("\"") || name.contains("\\")
            replacement = (quoted ? "\"\(escaped)\"" : escaped) + " "
        }
        return Edit(
            text: text.replacingCharacters(in: swiftRange, with: replacement),
            cursor: range.location + replacement.utf16.count
        )
    }

    public static func examples(options: SearchPlanOptions) -> [String] {
        exampleQueries(options: options)
    }
}
