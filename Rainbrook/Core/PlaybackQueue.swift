import Foundation
import MusicIndexFFI

public func shuffledQueueItems(_ items: [QueueItem], seed: UInt64 = UInt64.random(in: .min ... .max)) -> [QueueItem] {
    let keys = items.map { ShuffleKey(artist: $0.artist, release: $0.feedGuid) }
    return shuffleOrder(keys: keys, seed: seed).map { items[Int($0)] }
}

extension QueueItem {
    public func rowLines(language: String = appLanguage) -> [RowLine] {
        let item = RowItem(kind: group == .podcast ? .episode : .track,
                           credit: artist.flatMap { $0.isEmpty ? nil : $0 },
                           durationSecs: durationSeconds.flatMap { Int64(exactly: $0.rounded(.towardZero)) })
        return MusicIndexFFI.rowLines(list: .queue, item: item, language: language)
    }
}

extension QueueItem: Identifiable {
    public var audioURL: URL? { URL(string: audioUrl) }
    public var cover: Cover? {
        Cover(imageUrl, source: isPrivate ? .privateFeed : .index)
    }
    public var isPrivate: Bool { isPrivateKey(key: feedGuid) || isPrivateKey(key: trackGuid) }

    public init(
        id: String = UUID().uuidString, group: MediumGroup, feedGuid: String, trackGuid: String, title: String,
        artist: String? = nil, imageURL: URL? = nil, audioURL: URL, candidates: [MediaCandidate] = [],
        versions: [MediaCandidate] = [], durationSeconds: Double? = nil, isExplicit: Bool = false
    ) {
        self.init(id: id, group: group, feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
                  imageAddress: imageURL?.absoluteString, audioURL: audioURL, candidates: candidates,
                  versions: versions, durationSeconds: durationSeconds, isExplicit: isExplicit)
    }

    init(
        id: String = UUID().uuidString, group: MediumGroup, feedGuid: String, trackGuid: String, title: String,
        artist: String? = nil, imageAddress: String?, audioURL: URL, candidates: [MediaCandidate] = [],
        versions: [MediaCandidate] = [], durationSeconds: Double? = nil, isExplicit: Bool = false
    ) {
        // musicindex ADR 0150 R-SOURCEORDER-3 item 4: the record keeps the candidates of its source. A caller with only
        // a URL gets one candidate from that URL.
        self.init(isExplicit: isExplicit, group: group, id: id, feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
                  imageUrl: imageAddress, audioUrl: audioURL.absoluteString,
                  candidates: candidates.isEmpty ? TrackSources.candidates(audioURL: audioURL.absoluteString) : candidates,
                  versions: versions, durationSeconds: durationSeconds)
    }

    /// Gives the copy in **Queue** a new UUID (ADR 0034).
    public func withNewID() -> QueueItem {
        var item = self
        item.id = UUID().uuidString
        return item
    }
}

extension IndexedQueueItem {
    /// The binding uses an unsigned index. A negative restore index starts at zero.
    public init(index: Int, item: QueueItem) {
        self.init(index: UInt32(clamping: index), item: item)
    }
}

extension PlaybackState {
    public var statusText: String? { playbackStatusText(state: self, language: appLanguage) }
    public var canStop: Bool { playbackCanStop(state: self) }
    public var errorMessage: String? { playbackErrorMessage(state: self, language: appLanguage) }
}

/// Stores the binding bytes in a file (ADR 0034).
public actor PlaybackQueueFileStore {
    private let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    public static func defaultFileURL() -> URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return support.appendingPathComponent("Rainbrook", isDirectory: true).appendingPathComponent("queue.json")
    }

    /// A missing file or a bad file gives an empty queue.
    public func load() async -> PlaybackQueue {
        PlaybackQueue.read(bytes: (try? Data(contentsOf: fileURL)) ?? Data())
    }

    /// Writes one atomic file. A write error does not throw.
    public func save(_ bytes: Data) async {
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? bytes.write(to: fileURL, options: .atomic)
    }
}
