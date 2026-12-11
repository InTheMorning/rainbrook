import Foundation

/// ADR 0044 items 38 and 41: one track occurrence with its own ID.
public struct PersonalPlaylistEntry: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let track: LibraryTrack

    public init(id: UUID = UUID(), track: LibraryTrack) {
        self.id = id
        self.track = track
    }
}

/// ADR 0044 item 38: a personal playlist with its entries in sequence.
public struct PersonalPlaylist: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let name: String
    public let created: Date
    public var entries: [PersonalPlaylistEntry]

    public init(id: UUID = UUID(), name: String, created: Date, entries: [PersonalPlaylistEntry] = []) {
        self.id = id
        self.name = name
        self.created = created
        self.entries = entries
    }
}

/// ADR 0044 items 38 to 43: the personal playlists and their changes.
public struct PersonalPlaylists: Codable, Equatable, Sendable {
    public var playlists: [PersonalPlaylist]

    public init() {
        playlists = []
    }

    public func playlist(id: UUID) -> PersonalPlaylist? {
        playlists.first { $0.id == id }
    }

    /// ADR 0044 items 39 and 40: creates a named playlist with the given tracks.
    public mutating func create(name: String, tracks: [LibraryTrack], now: Date) -> UUID? {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return nil }
        let playlist = PersonalPlaylist(
            name: name, created: now, entries: tracks.map { PersonalPlaylistEntry(track: $0) }
        )
        playlists.append(playlist)
        return playlist.id
    }

    /// ADR 0044 items 40 and 41: adds each track at the end, with duplicates.
    public mutating func add(_ tracks: [LibraryTrack], to id: UUID) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].entries.append(contentsOf: tracks.map { PersonalPlaylistEntry(track: $0) })
    }

    /// ADR 0044 item 43: uses the destination index before the selected entries leave the list.
    public mutating func move(in id: UUID, from source: IndexSet, to destination: Int) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        var entries = playlists[index].entries
        let selected = source.filter(entries.indices.contains).map { entries[$0] }
        guard !selected.isEmpty else { return }
        let removedBeforeDestination = source.filter { $0 < destination }.count
        entries = entries.enumerated().compactMap { source.contains($0.offset) ? nil : $0.element }
        let insertionIndex = min(max(destination - removedBeforeDestination, 0), entries.count)
        entries.insert(contentsOf: selected, at: insertionIndex)
        playlists[index].entries = entries
    }

    public mutating func remove(entryIDs: Set<UUID>, from id: UUID) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[index].entries.removeAll { entryIDs.contains($0.id) }
    }

    /// Restores missing playlists and entries.
    public func restoring(_ before: PersonalPlaylists) -> PersonalPlaylists {
        var restored = self
        for (index, playlist) in before.playlists.enumerated() {
            if let current = restored.playlists.firstIndex(where: { $0.id == playlist.id }) {
                var ids = Set(restored.playlists[current].entries.map(\.id))
                for (entryIndex, entry) in playlist.entries.enumerated() where ids.insert(entry.id).inserted {
                    let insertion = min(entryIndex, restored.playlists[current].entries.count)
                    restored.playlists[current].entries.insert(entry, at: insertion)
                }
            } else {
                restored.playlists.insert(playlist, at: min(index, restored.playlists.count))
            }
        }
        return restored
    }

    public mutating func delete(id: UUID) {
        playlists.removeAll { $0.id == id }
    }
}

public typealias PersonalPlaylistStore = JSONFileStore<PersonalPlaylists>

extension PersonalPlaylistStore {
    public static var standardPlaylists: PersonalPlaylistStore {
        .standard(name: "playlists.json", empty: PersonalPlaylists())
    }
}
