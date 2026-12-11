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
