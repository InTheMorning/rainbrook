import MusicIndexFFI

public enum FilterStateText {
    public static func line(_ state: FilterState) -> String? {
        switch state {
        case .off, .full: nil
        case .partial(_, let note), .tooManyExclusions(let note): note
        case .noRow: appText("No result. The saved filter removes each row.")
        }
    }

    public static func artistNamesLine(
        _ state: FilterState?, isCurrentRequest: Bool, fields: SearchFields
    ) -> String? {
        guard isCurrentRequest, fields.nameList != nil, let state else { return nil }
        return line(state)
    }

    /// The text for a failed name request (ADR 0042 item 12). It shows only for the request of the current text.
    public static func namesFailureLine(
        _ state: ListState?, isCurrentRequest: Bool, fields: SearchFields
    ) -> String? {
        guard isCurrentRequest, fields.nameList != nil, case .failed = state else { return nil }
        return appText("Names from Music Index did not load. The next change of the text tries again.")
    }

    public static func libraryLine(_ missing: [String]) -> String? {
        missing.isEmpty ? nil : appText("This list does not apply %@ of the saved filter", missing.joined(separator: ", "))
    }
}
