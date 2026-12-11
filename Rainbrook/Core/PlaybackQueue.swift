import Foundation
import MusicIndexFFI

extension QueueItem: Identifiable {
    public var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
    public var audioURL: URL? { URL(string: audioUrl) }
    public var cover: Cover? {
        Cover(imageURL, source: feedGuid.hasPrefix("private:") || trackGuid.hasPrefix("private:") ? .privateFeed : .index)
    }

    public init(
        id: String = UUID().uuidString, feedGuid: String, trackGuid: String, title: String,
        artist: String? = nil, imageURL: URL? = nil, audioURL: URL, durationSeconds: Double? = nil
    ) {
        self.init(id: id, feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
                  imageUrl: imageURL?.absoluteString, audioUrl: audioURL.absoluteString, durationSeconds: durationSeconds)
    }

    /// Gives the Up Next copy a new UUID (ADR 0034).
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
    public var statusText: String? { playbackStatusText(state: self) }
    public var canStop: Bool { playbackCanStop(state: self) }
    public var errorMessage: String? { playbackErrorMessage(state: self) }
}

/// Stores the binding bytes in a file (ADR 0034).
public actor PlaybackQueueFileStore {
    private let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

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
