#if os(iOS)
import Foundation
import Combine
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
final class LibraryModel: ObservableObject {
    @Published private(set) var contents: LibraryContents
    @Published private(set) var error: String?
    private let store: LibraryStore

    init(store: LibraryStore = .standard) {
        self.store = store
        contents = store.read()
    }

    func change(
        titles: [String], unit: ActionUnit, anchorID: String?, removing: Bool,
        update: (inout LibraryContents) -> Void
    ) -> ActionMessage? {
        let before = contents
        var updated = before
        update(&updated)
        guard updated != before, save(updated) else { return nil }
        let name = ActionMessageText.name(titles: titles, unit: unit)
        let text = removing ? ActionMessageText.removedFromLibrary(name) : ActionMessageText.addedToLibrary(name)
        return ActionMessage(anchorID: anchorID, text: text, undo: .library(before: before))
    }

    func restore(_ before: LibraryContents) {
        save(before)
    }

    @discardableResult
    private func save(_ updated: LibraryContents) -> Bool {
        do {
            try store.write(updated)
            contents = updated
            error = nil
            return true
        } catch {
            self.error = "The Library could not be saved. Try again."
            return false
        }
    }
}
#endif
