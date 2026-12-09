import MusicIndexFFI

public enum FilterStateText {
    public static func line(_ state: FilterState) -> String? {
        switch state {
        case .off, .full: nil
        case .partial(_, let note), .tooManyExclusions(let note): note
        case .noRow: "No result. The saved filter removes each row."
        }
    }

    public static func artistNamesLine(
        _ state: FilterState?, isCurrentRequest: Bool, fields: SearchFields
    ) -> String? {
        guard isCurrentRequest, fields.error == nil, fields.list.names?.token == "artist:", let state else { return nil }
        return line(state)
    }

    public static func libraryLine(_ missing: [String]) -> String? {
        missing.isEmpty ? nil : "This list does not apply \(missing.joined(separator: ", ")) of the saved filter"
    }
}

extension FilterState {
    public var blocksRequest: Bool {
        switch self {
        case .noRow, .tooManyExclusions: true
        default: false
        }
    }
}

public struct CatalogFilterState: Sendable {
    private let filter: ListFilter?
    public let state: FilterState

    public init(route: MusicIndexRoute? = nil, filter: ListFilter? = nil) {
        self.filter = filter
        state = route?.filterParams(filter).state ?? .off
    }

    public func line(for current: ListFilter?) -> String? {
        filter == current ? FilterStateText.line(state) : nil
    }
}

/// musicindex ADR 0128 R-QUERY-26 item 8: the rows of a list belong to the saved filter of their request. A load for
/// a new filter removes the rows of the previous filter at its start, so a failed request shows no previous row. A
/// response to a request with the previous filter does not change the rows.
public struct CatalogRows<Row: Sendable>: Sendable {
    public var rows: [Row] = []
    private var filter: ListFilter?

    public init() {}

    public mutating func begin(filter: ListFilter?) {
        guard filter != self.filter else { return }
        rows = []
        self.filter = filter
    }

    public mutating func finish(_ rows: [Row], filter: ListFilter?) {
        guard filter == self.filter else { return }
        self.rows = rows
    }
}
