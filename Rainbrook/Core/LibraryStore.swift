import Foundation
import MusicIndexFFI

/// ADR 0044 item 4: the stored data of a Library track.
public struct LibraryTrack: Codable, Equatable, Hashable, Sendable, Identifiable {
    public var id: String { trackGuid }
    public let feedGuid: String
    public let trackGuid: String
    public let title: String
    public let artist: String
    public var artistInputs: LibraryArtistInputs?
    public let releaseTitle: String
    public var typeWord: String
    /// The stated kind and the track count of the release feed. A file from before 2026-12-07 has neither.
    public var releaseKind: String?
    public var trackCount: Int?
    public var source: LibrarySource?
    public var medium: String?
    public var podcastGuid: String?
    public var valueBlocks: [StoredPrivateFeedValueBlock]?
    public let releaseDate: Date?
    public let durationSeconds: Int?
    public let artworkURL: URL?
    public let audioURL: URL
    public var match: String?
    public var itemGuid: String?
    public var channelValueBlocks: [StoredPrivateFeedValueBlock]?

    public init(
        feedGuid: String, trackGuid: String, title: String, artist: String,
        releaseTitle: String, typeWord: String, releaseDate: Date? = nil,
        durationSeconds: Int? = nil, artworkURL: URL? = nil, audioURL: URL,
        artistInputs: LibraryArtistInputs? = nil, releaseKind: String? = nil, trackCount: Int? = nil,
        source: LibrarySource? = nil, medium: String? = nil, podcastGuid: String? = nil,
        valueBlocks: [StoredPrivateFeedValueBlock]? = nil
    ) {
        self.source = source
        self.medium = medium
        self.podcastGuid = podcastGuid
        self.valueBlocks = valueBlocks
        self.releaseKind = releaseKind
        self.trackCount = trackCount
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

    /// ADR 0044 item 45: combines the track data with its release data. Nil when Swift cannot read the audio URL.
    public init?(item: FeedPageItem, release: FeedPageRelease) {
        let track = feedPageLibraryTrack(item: item, release: release)
        guard let audioURL = URL(string: track.audioUrl) else { return nil }
        self.init(
            feedGuid: track.feedGuid, trackGuid: track.trackGuid, title: track.title,
            artist: track.artist ?? "", releaseTitle: release.title, typeWord: release.typeWord ?? "",
            releaseDate: release.releaseDate.map { Date(timeIntervalSince1970: Double($0)) },
            durationSeconds: track.durationSecs.map(Int.init),
            artworkURL: track.imageUrl.flatMap(URL.init(string:)), audioURL: audioURL,
            artistInputs: LibraryArtistInputs(release: release), releaseKind: release.releaseKind,
            trackCount: Int(exactly: release.trackCount)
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
    public var typeWord: String
    /// The stated kind and the track count of the feed. A file from before 2026-12-07 has neither.
    public var releaseKind: String?
    public var trackCount: Int?
    public var source: LibrarySource?
    public var medium: String?
    public var podcastGuid: String?
    public var valueBlocks: [StoredPrivateFeedValueBlock]?
    public let releaseDate: Date?
    public let artworkURL: URL?
    public var tracks: [LibraryTrack]

    public init(
        feedGuid: String, title: String, artist: String, typeWord: String,
        releaseDate: Date? = nil, artworkURL: URL? = nil, tracks: [LibraryTrack],
        artistInputs: LibraryArtistInputs? = nil, releaseKind: String? = nil, trackCount: Int? = nil,
        source: LibrarySource? = nil, medium: String? = nil, podcastGuid: String? = nil,
        valueBlocks: [StoredPrivateFeedValueBlock]? = nil
    ) {
        self.source = source
        self.medium = medium
        self.podcastGuid = podcastGuid
        self.valueBlocks = valueBlocks
        self.releaseKind = releaseKind
        self.trackCount = trackCount
        self.feedGuid = feedGuid
        self.title = title
        self.artist = artist
        self.artistInputs = artistInputs
        self.typeWord = typeWord
        self.releaseDate = releaseDate
        self.artworkURL = artworkURL
        self.tracks = tracks
    }

    public init?(feedGuid: String, release: FeedPageRelease, rows: [FeedPageRow]) {
        let items = rows.compactMap(\.item)
        guard !items.isEmpty else { return nil }
        self.init(
            feedGuid: feedGuid, title: release.title, artist: release.releaseArtist ?? "", typeWord: release.typeWord ?? "",
            releaseDate: release.releaseDate.map { Date(timeIntervalSince1970: Double($0)) },
            artworkURL: release.imageUrl.flatMap(URL.init(string:)),
            tracks: items.compactMap { LibraryTrack(item: $0, release: release) }, artistInputs: LibraryArtistInputs(release: release),
            releaseKind: release.releaseKind, trackCount: Int(exactly: release.trackCount)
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

    /// Operator choice, 2026-12-07: the Library computes each type word again with `releaseTypeWord` of the binding
    /// (musicindex ADR 0122 R-CLIENT-2) when it loads.
    public func withTypeWordsAgain() -> LibraryContents {
        var contents = self
        for index in contents.releases.indices {
            let release = contents.releases[index]
            if release.isPrivate { continue }
            let word = Self.typeWord(
                stored: release.typeWord, releaseKind: release.releaseKind, trackCount: release.trackCount,
                storedTrackCount: release.tracks.count
            )
            contents.releases[index].typeWord = word
            for (position, track) in release.tracks.enumerated() {
                contents.releases[index].tracks[position].typeWord = Self.typeWord(
                    stored: track.typeWord, releaseKind: track.releaseKind, trackCount: track.trackCount,
                    storedTrackCount: release.tracks.count
                )
            }
        }
        for index in contents.singleTracks.indices {
            let track = contents.singleTracks[index]
            if track.isPrivate { continue }
            contents.singleTracks[index].typeWord = Self.typeWord(
                stored: track.typeWord, releaseKind: track.releaseKind, trackCount: track.trackCount, storedTrackCount: 0
            )
        }
        return contents
    }

    /// An item with a stated kind or a count uses them. An item from a file before 2026-12-07 has neither:
    /// - Its "Album", "EP" or "Single" came from a stated kind, so the word stays.
    /// - Its "Release" came from no stated kind. The stored tracks of a release give the count. A single track has no
    ///   count, so it gets no type word.
    static func typeWord(stored: String, releaseKind: String?, trackCount: Int?, storedTrackCount: Int) -> String {
        guard releaseKind == nil, trackCount == nil else {
            return releaseTypeWord(medium: "music", releaseKind: releaseKind, trackCount: trackCount.map(Int64.init)) ?? ""
        }
        guard stored == "Release" else { return stored }
        let count = storedTrackCount > 0 ? Int64(storedTrackCount) : nil
        return releaseTypeWord(medium: "music", releaseKind: nil, trackCount: count) ?? ""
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

    /// Operator choice, 2026-12-07: a type word that changes on load is saved.
    public func read() -> LibraryContents {
        let stored = store.read()
        let contents = stored.withTypeWordsAgain()
        if contents != stored { try? store.write(contents) }
        return contents
    }

    public func write(_ contents: LibraryContents) throws {
        try store.write(contents)
    }
}
