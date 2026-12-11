import Foundation

/// ADR 0044 items 28 and 33: audio files, pending deletions and the kept download queue.
public struct DownloadStore: Sendable {
    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    public static var standard: DownloadStore {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return DownloadStore(folder: support.appendingPathComponent("Rainbrook", isDirectory: true)
            .appendingPathComponent("Downloads", isDirectory: true))
    }

    public func store(_ temporary: URL, job: DownloadJob) throws -> URL {
        try prepareFolder()
        let sourceExtension = job.audioURL.pathExtension
        let fileExtension = sourceExtension.isEmpty ? "mp3" : sourceExtension
        let destination = folder.appendingPathComponent(Self.stem(job.trackGuid)).appendingPathExtension(fileExtension)
        let previous = audioFiles().filter { Self.guid($0) == job.trackGuid }
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: temporary, to: destination)
        for file in previous where file != destination { try? FileManager.default.removeItem(at: file) }
        return destination
    }

    public func file(trackGuid: String) -> URL? {
        audioFiles().first { Self.guid($0) == trackGuid }
    }

    public func downloadedTrackGuids() -> Set<String> {
        Set(audioFiles().compactMap(Self.guid))
    }

    public func delete(trackGuids: Set<String>) {
        for file in audioFiles() {
            if let guid = Self.guid(file), trackGuids.contains(guid) { try? FileManager.default.removeItem(at: file) }
        }
    }

    public func readPendingDeletions() -> Set<String> {
        read(Set<String>.self, name: "pending-deletions.json") ?? []
    }

    public func writePendingDeletions(_ trackGuids: Set<String>) throws {
        try write(trackGuids, name: "pending-deletions.json")
    }

    public func readQueue() -> DownloadQueue {
        read(DownloadQueue.self, name: "queue.json") ?? DownloadQueue()
    }

    public func writeQueue(_ queue: DownloadQueue) throws {
        try write(queue, name: "queue.json")
    }

    private func prepareFolder() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if !os(Linux)
        var url = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
        #endif
    }

    private func read<Value: Decodable>(_ type: Value.Type, name: String) -> Value? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(name)) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func write<Value: Encodable>(_ value: Value, name: String) throws {
        let data = try JSONEncoder().encode(value)
        try prepareFolder()
        try data.write(to: folder.appendingPathComponent(name), options: .atomic)
    }

    private func audioFiles() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey]
        )) ?? []
        return files.filter { Self.guid($0) != nil && (try? $0.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true }
    }

    private static func stem(_ guid: String) -> String {
        "track-" + Data(guid.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
    }

    private static func guid(_ file: URL) -> String? {
        let stem = file.deletingPathExtension().lastPathComponent
        guard stem.hasPrefix("track-") else { return nil }
        let encoded = String(stem.dropFirst(6)).replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        guard let data = Data(base64Encoded: encoded) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

/// ADR 0044 item 29: the player uses a downloaded file before the audio URL.
public enum PlaybackSource {
    public static func url(for item: QueueItem, store: DownloadStore) -> URL? {
        store.file(trackGuid: item.trackGuid) ?? item.audioURL
    }
}
