import Foundation

/// ADR 0044 item 4: the stored data of a Library track.
public struct LibraryTrack: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String { trackGuid }
    public let feedGuid: String
    public let trackGuid: String
    public let title: String
    public let artist: String
    public var artistInputs: LibraryArtistInputs?
    public let releaseTitle: String
    public let typeWord: String
    public let releaseDate: Date?
    public let durationSeconds: Int?
    public let artworkURL: URL?
    public let audioURL: URL

    public init(
        feedGuid: String, trackGuid: String, title: String, artist: String,
        releaseTitle: String, typeWord: String, releaseDate: Date? = nil,
        durationSeconds: Int? = nil, artworkURL: URL? = nil, audioURL: URL,
        artistInputs: LibraryArtistInputs? = nil
    ) {
        self.feedGuid = feedGuid
        self.trackGuid = trackGuid
        self.title = title
        self.artist = artist
        self.artistInputs = artistInputs
        self.releaseTitle = releaseTitle
        self.typeWord = typeWord
        self.releaseDate = releaseDate
        self.durationSeconds = durationSeconds
        self.artworkURL = artworkURL
        self.audioURL = audioURL
    }

    /// ADR 0044 item 45: combines the track data with its release data.
    public init(item: QueueItem, release: BrowserContext.Release) {
        self.init(
            feedGuid: item.feedGuid, trackGuid: item.trackGuid, title: item.title,
            artist: item.artist ?? release.artist, releaseTitle: release.title, typeWord: release.typeWord,
            releaseDate: release.date, durationSeconds: item.durationSeconds.map(Int.init),
            artworkURL: item.imageURL ?? release.artworkURL, audioURL: item.audioURL,
            artistInputs: release.artistInputs
        )
    }

    /// ADR 0044 item 7: gives a queue item for a new play.
    public var queueItem: QueueItem {
        QueueItem(
            feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
            imageURL: artworkURL, audioURL: audioURL, durationSeconds: durationSeconds.map(Double.init)
        )
    }
}

/// ADR 0044 items 2 and 4: a Library release with its playable tracks.
public struct LibraryRelease: Codable, Equatable, Sendable, Identifiable {
    public var id: String { feedGuid }
    public let feedGuid: String
    public let title: String
    public let artist: String
    public var artistInputs: LibraryArtistInputs?
    public let typeWord: String
    public let releaseDate: Date?
    public let artworkURL: URL?
    public var tracks: [LibraryTrack]

    public init(
        feedGuid: String, title: String, artist: String, typeWord: String,
        releaseDate: Date? = nil, artworkURL: URL? = nil, tracks: [LibraryTrack],
        artistInputs: LibraryArtistInputs? = nil
    ) {
        self.feedGuid = feedGuid
        self.title = title
        self.artist = artist
        self.artistInputs = artistInputs
        self.typeWord = typeWord
        self.releaseDate = releaseDate
        self.artworkURL = artworkURL
        self.tracks = tracks
    }

    public init?(feedGuid: String, context: BrowserContext) {
        guard context.kind == .album, context.canPlay, let release = context.release else { return nil }
        self.init(
            feedGuid: feedGuid, title: release.title, artist: release.artist, typeWord: release.typeWord,
            releaseDate: release.date, artworkURL: release.artworkURL,
            tracks: context.items.map { LibraryTrack(item: $0, release: release) }, artistInputs: release.artistInputs
        )
    }

}

/// ADR 0044 items 2 to 4: the contents of the Library file.
public struct LibraryContents: Codable, Equatable, Sendable {
    public var releases: [LibraryRelease]
    public var singleTracks: [LibraryTrack]

    public init(releases: [LibraryRelease] = [], singleTracks: [LibraryTrack] = []) {
        self.releases = releases
        self.singleTracks = singleTracks
    }

    public var allTracks: [LibraryTrack] {
        var seen = Set<String>()
        return (releases.flatMap(\.tracks) + singleTracks).filter { seen.insert($0.trackGuid).inserted }
    }

    public func release(feedGuid: String) -> LibraryRelease? {
        releases.first { $0.feedGuid == feedGuid }
    }

    public func contains(feedGuid: String) -> Bool {
        releases.contains { $0.feedGuid == feedGuid }
    }

    public func contains(trackGuid: String) -> Bool {
        singleTracks.contains { $0.trackGuid == trackGuid }
            || releases.contains { $0.tracks.contains { $0.trackGuid == trackGuid } }
    }

    public mutating func add(_ release: LibraryRelease) {
        if let index = releases.firstIndex(where: { $0.feedGuid == release.feedGuid }) {
            releases[index] = release
        } else {
            releases.append(release)
        }
        let guids = Set(release.tracks.map(\.trackGuid))
        singleTracks.removeAll { guids.contains($0.trackGuid) }
    }

    public mutating func add(_ track: LibraryTrack) {
        guard !contains(trackGuid: track.trackGuid) else { return }
        singleTracks.append(track)
    }

    public mutating func removeRelease(feedGuid: String) {
        releases.removeAll { $0.feedGuid == feedGuid }
    }

    /// ADR 0044 item 3: removes each containing release and keeps its other tracks as single tracks.
    public mutating func removeTrack(trackGuid: String) {
        let removed = releases.filter { $0.tracks.contains { $0.trackGuid == trackGuid } }
        releases.removeAll { $0.tracks.contains { $0.trackGuid == trackGuid } }
        singleTracks.removeAll { $0.trackGuid == trackGuid }
        for track in removed.flatMap(\.tracks) where track.trackGuid != trackGuid {
            add(track)
        }
    }
}

/// ADR 0044 items 4 and 38: reads and writes a JSON file in Application Support.
public struct JSONFileStore<Value: Codable & Sendable>: Sendable {
    private let fileURL: URL
    private let empty: Value

    public init(fileURL: URL, empty: Value) {
        self.fileURL = fileURL
        self.empty = empty
    }

    public static func standard(name: String, empty: Value) -> JSONFileStore<Value> {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return JSONFileStore(fileURL: folder.appendingPathComponent("Rainbrook", isDirectory: true)
            .appendingPathComponent(name), empty: empty)
    }

    public func read() -> Value {
        guard let data = try? Data(contentsOf: fileURL),
              let value = try? JSONDecoder().decode(Value.self, from: data) else {
            return empty
        }
        return value
    }

    public func write(_ value: Value) throws {
        let data = try JSONEncoder().encode(value)
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}

/// ADR 0044 item 4: reads and writes the Library in Application Support.
public struct LibraryStore: Sendable {
    private let store: JSONFileStore<LibraryContents>

    public init(fileURL: URL) {
        store = JSONFileStore(fileURL: fileURL, empty: LibraryContents())
    }

    private init(store: JSONFileStore<LibraryContents>) {
        self.store = store
    }

    public static var standard: LibraryStore {
        LibraryStore(store: .standard(name: "library.json", empty: LibraryContents()))
    }

    public func read() -> LibraryContents {
        store.read()
    }

    public func write(_ contents: LibraryContents) throws {
        try store.write(contents)
    }
}
