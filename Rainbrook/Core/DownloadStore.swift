import Foundation
import MusicIndexFFI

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
        let destination = folder.appendingPathComponent(
            downloadFileName(trackGuid: job.trackGuid, audioUrl: job.audioUrl))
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
        Set(MusicIndexFFI.readPendingDeletions(bytes: readPendingDeletionsBytes() ?? Data()))
    }

    public func writePendingDeletions(_ trackGuids: Set<String>) throws {
        try writePendingDeletionsBytes(MusicIndexFFI.writePendingDeletions(trackGuids: Array(trackGuids)))
    }

    public func readQueue() -> DownloadQueue {
        DownloadQueue.read(bytes: readQueueBytes() ?? Data())
    }

    public func writeQueue(_ queue: DownloadQueue) throws {
        try writeQueueBytes(queue.write())
    }

    public func readQueueBytes() -> Data? { read(name: "queue.json") }
    public func readPendingDeletionsBytes() -> Data? { read(name: "pending-deletions.json") }
    public func writeQueueBytes(_ bytes: Data) throws { try write(bytes, name: "queue.json") }
    public func writePendingDeletionsBytes(_ bytes: Data) throws { try write(bytes, name: "pending-deletions.json") }

    private func prepareFolder() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if !os(Linux)
        var url = folder
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try url.setResourceValues(values)
        #endif
    }

    private func read(name: String) -> Data? {
        try? Data(contentsOf: folder.appendingPathComponent(name))
    }

    private func write(_ data: Data, name: String) throws {
        try prepareFolder()
        try data.write(to: folder.appendingPathComponent(name), options: .atomic)
    }

    private func audioFiles() -> [URL] {
        let files = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey]
        )) ?? []
        return files.filter { Self.guid($0) != nil && (try? $0.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true }
    }

    private static func guid(_ file: URL) -> String? {
        downloadTrackGuid(fileName: file.lastPathComponent)
    }
}
