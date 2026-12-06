#if os(iOS)
import Foundation
import Combine
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
final class PersonalPlaylistsModel: ObservableObject {
    @Published private(set) var contents: PersonalPlaylists
    @Published private(set) var error: String?
    @Published var message: ActionMessage?
    private let store: PersonalPlaylistStore

    init(store: PersonalPlaylistStore = .standardPlaylists) {
        self.store = store
        contents = store.read()
    }

    func change(text: String, anchorID: String?, reopen: UUID? = nil,
                update: (inout PersonalPlaylists) -> Void) -> ActionMessage? {
        message = nil
        let before = contents
        var updated = before
        update(&updated)
        guard updated != before, save(updated) else { return nil }
        return ActionMessage(anchorID: anchorID, text: text, undo: .playlists(before: before, reopen: reopen))
    }

    @discardableResult
    func restore(_ before: PersonalPlaylists) -> Bool {
        save(before)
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
