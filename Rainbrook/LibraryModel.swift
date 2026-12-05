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

    func add(_ release: LibraryRelease) {
        var updated = contents
        updated.add(release)
        save(updated)
    }

    func removeRelease(_ guid: String) {
        var updated = contents
        updated.removeRelease(feedGuid: guid)
        save(updated)
    }

    func removeTrack(_ guid: String) {
        var updated = contents
        updated.removeTrack(trackGuid: guid)
        save(updated)
    }

    private func save(_ updated: LibraryContents) {
        do {
            try store.write(updated)
            contents = updated
            error = nil
        } catch {
            self.error = "The Library could not be saved. Try again."
        }
    }
}
#endif
