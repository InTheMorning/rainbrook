#if os(iOS)
import Foundation
import Combine
import MusicIndexFFI
import RainbrookCore

@MainActor
final class PersonalPlaylistsModel: ObservableObject {
    @Published private(set) var contents: MusicIndexFFI.PlaylistsView
    @Published private(set) var error: String?
    private let model = MusicIndexFFI.PlaylistsModel()
    private let store: PersonalPlaylistStore

    init(store: PersonalPlaylistStore = .standardPlaylists) {
        self.store = store
        _ = try? model.update(event: .load(json: store.readBytes()))
        contents = model.view()
    }

    func snapshot() -> PlaylistsSnapshot { model.snapshot() }

    @discardableResult
    func change(_ event: PlaylistsEvent) -> PlaylistsSnapshot? {
        let before = model.snapshot()
        do {
            let effects = try model.update(event: event)
            guard !effects.isEmpty else { return nil }
            try save(effects)
            return before
        } catch {
            failed()
            return nil
        }
    }

    /// Gives the first entries of the new playlist, or nil when the app cannot save it.
    func create(name: String, tracks: [LibraryTrack]) -> AddedPlaylistEntries? {
        let id = UUID().uuidString
        let entries = entries(tracks)
        return added(entries, to: id, by: .create(id: id, name: name, entries: entries,
                                                  nowMs: UInt64(Date().timeIntervalSince1970 * 1_000)))
    }

    func add(_ tracks: [LibraryTrack], to id: String) -> AddedPlaylistEntries? {
        let entries = entries(tracks)
        return added(entries, to: id, by: .add(playlistId: id, entries: entries))
    }

    private func added(_ entries: [PersonalPlaylistEntry], to id: String, by event: PlaylistsEvent) -> AddedPlaylistEntries? {
        guard change(event) != nil, let playlist = contents.playlists.first(where: { $0.id == id }) else { return nil }
        return AddedPlaylistEntries(playlistID: id, name: playlist.name, entryIDs: entries.map(\.id))
    }

    private func entries(_ tracks: [LibraryTrack]) -> [PersonalPlaylistEntry] {
        tracks.map { PersonalPlaylistEntry(id: UUID().uuidString, track: $0) }
    }

    @discardableResult
    func restore(_ before: PlaylistsSnapshot) -> Bool {
        do {
            try save(model.restore(snapshot: before))
            return true
        } catch {
            failed()
            return false
        }
    }

    private func save(_ effects: [PlaylistsEffect]) throws {
        for case .savePlaylists(let bytes) in effects { try store.writeBytes(bytes) }
        contents = model.view()
        error = nil
    }

    private func failed() {
        _ = try? model.update(event: .load(json: store.readBytes()))
        contents = model.view()
        error = appText("The playlists could not be saved. Try again.")
    }
}
#endif
