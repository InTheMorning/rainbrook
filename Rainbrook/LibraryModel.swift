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
    @Published private(set) var artistData: LibraryArtists.Data?
    private let artistCache = LibraryArtistData()
    private var loadingArtists = false
    private let store: LibraryStore

    init(store: LibraryStore = .standard) {
        self.store = store
        contents = store.read()
    }

    func loadArtists(client: MusicIndexClient, follows: FollowList, refresh: Bool = false) async {
        while loadingArtists {
            do { try await Task.sleep(for: .milliseconds(50)) }
            catch { return }
        }
        guard !Task.isCancelled else { return }
        loadingArtists = true
        defer { loadingArtists = false }
        let now = ProcessInfo.processInfo.systemUptime
        for guid in LibraryArtists.missingFeedGuids(contents) {
            guard !Task.isCancelled else { return }
            guard let feed: FeedResponse = try? await client.object(.feed(guid: guid), now: now),
                  !Task.isCancelled else { continue }
            var updated = contents
            updated.setArtistInputs(LibraryArtistInputs(feed: feed), feedGuid: guid)
            if updated != contents { save(updated) }
        }
        guard !Task.isCancelled else { return }
        if LibraryArtists.needsFacts(contents, follows: follows) {
            let loaded = await artistCache.read(client: client, now: now, refresh: refresh)
            guard !Task.isCancelled else { return }
            artistData = loaded
        } else {
            artistData = nil
        }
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
