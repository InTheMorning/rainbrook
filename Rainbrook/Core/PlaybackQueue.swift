import Foundation

/// One on-demand item in the playback queue. ADR 0034 §The parts of the queue.
public struct QueueItem: Codable, Equatable, Sendable, Identifiable {
    public let id: UUID
    public let feedGuid: String
    public let trackGuid: String
    public let title: String
    public let artist: String?
    public let imageURL: URL?
    public let audioURL: URL
    public let durationSeconds: Double?

    public var cover: Cover? {
        Cover(imageURL, source: feedGuid.hasPrefix("private:") || trackGuid.hasPrefix("private:") ? .privateFeed : .index)
    }

    public init(
        id: UUID = UUID(), feedGuid: String, trackGuid: String, title: String,
        artist: String? = nil, imageURL: URL? = nil, audioURL: URL, durationSeconds: Double? = nil
    ) {
        self.id = id
        self.feedGuid = feedGuid
        self.trackGuid = trackGuid
        self.title = title
        self.artist = artist
        self.imageURL = imageURL
        self.audioURL = audioURL
        self.durationSeconds = durationSeconds
    }
}

extension QueueItem {
    /// ADR 0034 §Start, add and remove item 2: gives a copy with a new identity for Up Next.
    public func withNewID() -> QueueItem {
        QueueItem(
            feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
            imageURL: imageURL, audioURL: audioURL, durationSeconds: durationSeconds
        )
    }
}

public struct IndexedQueueItem: Equatable, Sendable {
    public let index: Int
    public let item: QueueItem

    public init(index: Int, item: QueueItem) {
        self.index = index
        self.item = item
    }
}

public enum QueueOrigin: String, Codable, Equatable, Sendable {
    case context, upNext
}

/// The context, Up Next, current item and history of on-demand playback. ADR 0034.
public struct PlaybackQueue: Codable, Equatable, Sendable {
    private struct HistoryEntry: Codable, Equatable, Sendable {
        let item: QueueItem
        let origin: QueueOrigin
        let contextPosition: Int?
        let contextID: Int
    }

    public static let historyLimit = 50

    public private(set) var context: [QueueItem] = []
    public private(set) var contextTitle: String?
    public private(set) var contextPosition: Int?
    /// Changes with each new context, so that a history item from an earlier context is known.
    private var contextID = 0
    public private(set) var upNext: [QueueItem] = []
    private var historyEntries: [HistoryEntry] = []
    public var history: [QueueItem] { historyEntries.map(\.item) }
    public private(set) var current: QueueItem?
    public private(set) var currentOrigin: QueueOrigin?
    /// The position in seconds where the current item stopped. ADR 0034 §A station and a live item.
    public var resumeSeconds: Double = 0

    public init() {}

    /// Starts a context at its selected item. Up Next stays, as in ADR 0034 §Start, add and remove.
    public mutating func startContext(_ items: [QueueItem], at index: Int, title: String? = nil) {
        recordCurrent()
        context = items
        contextTitle = title
        contextID &+= 1
        if items.indices.contains(index) {
            contextPosition = index
            current = items[index]
            currentOrigin = .context
        } else {
            contextPosition = nil
            current = nil
            currentOrigin = nil
        }
        resumeSeconds = 0
    }

    /// Puts an item first in Up Next. ADR 0034 §Start, add and remove.
    public mutating func playNext(_ item: QueueItem) {
        upNext.insert(item, at: 0)
    }

    /// Puts an item last in Up Next. ADR 0034 §Start, add and remove.
    public mutating func addToQueue(_ item: QueueItem) {
        upNext.append(item)
    }

    /// ADR 0044 changes ADR 0034 item 2: puts the list first in Up Next, in list sequence.
    public mutating func playNext(_ items: [QueueItem]) {
        upNext.insert(contentsOf: items, at: 0)
    }

    /// ADR 0044 changes ADR 0034 item 2: puts the list last in Up Next, in list sequence.
    public mutating func addToQueue(_ items: [QueueItem]) {
        upNext.append(contentsOf: items)
    }

    public mutating func restoreUpNext(_ items: [IndexedQueueItem]) {
        for entry in items.sorted(by: { $0.index < $1.index }) {
            guard current?.id != entry.item.id, !upNext.contains(where: { $0.id == entry.item.id }) else { continue }
            upNext.insert(entry.item, at: max(0, min(entry.index, upNext.count)))
        }
    }

    /// Moves selected items within Up Next.
    public mutating func moveUpNext(from source: IndexSet, to destination: Int) {
        let selected = source.filter(upNext.indices.contains).map { upNext[$0] }
        guard !selected.isEmpty else { return }
        let removedBeforeDestination = source.filter { $0 < destination }.count
        upNext = upNext.enumerated().compactMap { source.contains($0.offset) ? nil : $0.element }
        let insertionIndex = min(max(destination - removedBeforeDestination, 0), upNext.count)
        upNext.insert(contentsOf: selected, at: insertionIndex)
    }

    /// Removes selected items from Up Next.
    public mutating func removeUpNext(at offsets: IndexSet) {
        upNext = upNext.enumerated().compactMap { offsets.contains($0.offset) ? nil : $0.element }
    }

    /// Removes all items from Up Next. ADR 0034 §Start, add and remove.
    public mutating func clearUpNext() {
        upNext.removeAll()
    }

    /// Records the current item and starts the next item. Gives nil at the end of the queue. The current item then
    /// stays current and does not go into the history (ADR 0034 §The end of the queue item 1).
    @discardableResult
    public mutating func advance() -> QueueItem? {
        if !upNext.isEmpty {
            recordCurrent()
            current = upNext.removeFirst()
            currentOrigin = .upNext
            resumeSeconds = 0
            return current
        }
        if let position = contextPosition, context.indices.contains(position + 1) {
            recordCurrent()
            contextPosition = position + 1
            current = context[position + 1]
            currentOrigin = .context
            resumeSeconds = 0
            return current
        }
        return nil
    }

    /// ADR 0034 §The end of the queue item 2: Repeat starts the context again.
    @discardableResult
    public mutating func restartContext() -> QueueItem? {
        guard let first = context.first else { return nil }
        recordCurrent()
        contextPosition = 0
        current = first
        currentOrigin = .context
        resumeSeconds = 0
        return first
    }

    /// Replays the newest history item and removes it from the history. ADR 0035 §Previous and Next of a track
    /// items 1, 2 and 4. The item that the listener leaves goes back to its place, not into the history. An item
    /// from an earlier context plays with the origin Up Next.
    @discardableResult
    public mutating func previousFromHistory() -> QueueItem? {
        guard !historyEntries.isEmpty else { return nil }
        let entry = historyEntries.removeFirst()
        if let current, currentOrigin == .upNext {
            upNext.insert(current, at: 0)
        }
        current = entry.item
        if entry.contextID == contextID {
            currentOrigin = entry.origin
            contextPosition = entry.contextPosition
        } else {
            currentOrigin = .upNext
        }
        resumeSeconds = 0
        return entry.item
    }

    private mutating func recordCurrent() {
        guard let current, let currentOrigin else { return }
        historyEntries.insert(
            HistoryEntry(
                item: current, origin: currentOrigin, contextPosition: contextPosition, contextID: contextID
            ),
            at: 0
        )
        if historyEntries.count > Self.historyLimit {
            historyEntries.removeLast(historyEntries.count - Self.historyLimit)
        }
    }
}

/// Stores the playback queue in a file. ADR 0034 §Persistence.
public actor PlaybackQueueFileStore {
    private let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// Loads the queue. A missing file or a bad file gives an empty queue.
    public func load() async -> PlaybackQueue {
        guard let data = try? Data(contentsOf: fileURL),
              let queue = try? JSONDecoder().decode(PlaybackQueue.self, from: data) else {
            return PlaybackQueue()
        }
        return queue
    }

    /// Writes the queue as one atomic file. A write error does not throw.
    public func save(_ queue: PlaybackQueue) async {
        guard let data = try? JSONEncoder().encode(queue) else { return }
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}
