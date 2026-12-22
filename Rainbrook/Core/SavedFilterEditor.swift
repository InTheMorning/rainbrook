import Foundation
import Observation

/// The model of the saved filter page (ADR 0058 items 70 to 73). It keeps the field text and the shown messages.
/// `SavedCatalogFilter` makes the check and stores the text.
@MainActor @Observable
public final class SavedFilterEditor {
    public private(set) var text: String
    public private(set) var errors: [String] = []
    public private(set) var warnings: [String] = []
    private let store: SavedCatalogFilter

    public init(store: SavedCatalogFilter) {
        self.store = store
        text = store.text
    }

    /// Item 73: a change of the text removes the shown errors and warnings.
    public func edit(_ text: String) {
        guard text != self.text else { return }
        self.text = text
        errors = []
        warnings = []
    }

    /// Items 70 to 72: removes the spaces at the ends, then checks and stores the text. An error keeps the previous
    /// saved text. The page shows each error and each warning of the check.
    public func save() {
        let trimmed = SearchFields.straightQuotes(text.trimmingCharacters(in: .whitespacesAndNewlines))
        let check = store.save(trimmed)
        text = trimmed
        errors = check.errors
        warnings = check.warnings
    }
}
