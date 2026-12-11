#if os(iOS)
import Foundation
import Combine
import RainbrookCore

@MainActor
final class PersonalPlaylistsModel: ObservableObject {
    @Published private(set) var contents: PersonalPlaylists
    @Published private(set) var error: String?
    private let store: PersonalPlaylistStore

    init(store: PersonalPlaylistStore = .standardPlaylists) {
        self.store = store
        contents = store.read()
    }

    @discardableResult
    func change(update: (inout PersonalPlaylists) -> Void) -> PersonalPlaylists? {
        let before = contents
        var updated = before
        update(&updated)
        guard updated != before, save(updated) else { return nil }
        return before
    }

    @discardableResult
    func restore(_ before: PersonalPlaylists) -> Bool {
        save(contents.restoring(before))
    }

    @discardableResult
    private func save(_ updated: PersonalPlaylists) -> Bool {
        do {
            try store.write(updated)
            contents = updated
            error = nil
            return true
        } catch {
            self.error = "The playlists could not be saved. Try again."
            return false
        }
    }
}
#endif
