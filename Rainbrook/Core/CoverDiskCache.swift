import Foundation

/// Stores cover bytes and validators. MoodbarRecords also stores its records in one. Only the owner changes this value.
public struct CoverDiskCache: Sendable {
    struct Entry: Codable, Sendable {
        let address: String
        var etag: String?
        var lastModified: String?
        var checkedAt: Date
    }
    struct Hit: Sendable {
        let data: Data
        let entry: Entry
        let version: UInt64
    }
    private struct Record: Sendable {
        var entry: Entry
        var bytes: Int
        /// Identifies the stored bytes. New bytes get a new version.
        let version: UInt64
        var usedAt: Date
    }
    private let folder: URL
    private let maximumBytes: Int
    private var index: [String: Record] = [:]
    private var didReadFolder = false
    private var totalBytes = 0
    private var lastVersion: UInt64 = 0

    public init(folder: URL, maximumBytes: Int = 200_000_000) {
        self.folder = folder
        self.maximumBytes = max(0, maximumBytes)
    }

    mutating func read(_ url: URL, kind: CoverRequest.Kind = .original) -> Hit? {
        readFolder()
        let key = Self.key(url, kind: kind)
        guard var record = index[key], record.entry.address == url.absoluteString else { return nil }
        guard let data = try? Data(contentsOf: dataURL(key)),
              FileManager.default.fileExists(atPath: metadataURL(key).path) else {
            removeKey(key)
            return nil
        }
        record.usedAt = Date()
        try? FileManager.default.setAttributes([.modificationDate: record.usedAt], ofItemAtPath: dataURL(key).path)
        index[key] = record
        return Hit(data: data, entry: record.entry, version: record.version)
    }

    /// Gives the version of the stored bytes, or nil when the cover did not go to the disk.
    /// A write that fails before the new bytes replace the old bytes keeps the old cover.
    @discardableResult
    mutating func write(_ data: Data, for url: URL, etag: String?, lastModified: String?, checkedAt: Date,
                        kind: CoverRequest.Kind = .original) -> UInt64? {
        readFolder()
        let key = Self.key(url, kind: kind)
        let entry = Entry(address: url.absoluteString, etag: etag, lastModified: lastModified, checkedAt: checkedAt)
        guard let metadata = try? JSONEncoder().encode(entry) else { return nil }
        guard data.count <= maximumBytes, metadata.count <= maximumBytes - data.count else {
            removeKey(key)
            return nil
        }
        let bytes = data.count + metadata.count
        let oldBytes = index[key]?.bytes ?? 0
        makeRoom(for: bytes, replacing: oldBytes, key: key)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try data.write(to: dataURL(key), options: .atomic)
        } catch { return nil }
        do {
            try metadata.write(to: metadataURL(key), options: .atomic)
        } catch {
            removeKey(key)
            return nil
        }
        let usedAt = Date()
        try? FileManager.default.setAttributes([.modificationDate: usedAt], ofItemAtPath: dataURL(key).path)
        lastVersion += 1
        index[key] = Record(entry: entry, bytes: bytes, version: lastVersion, usedAt: usedAt)
        totalBytes += bytes - oldBytes
        return lastVersion
    }

    /// Records a check that found no change. The bytes do not change.
    mutating func confirm(_ url: URL, version: UInt64, etag: String?, lastModified: String?, checkedAt: Date,
                          kind: CoverRequest.Kind = .original) {
        readFolder()
        let key = Self.key(url, kind: kind)
        guard var record = index[key], record.version == version else { return }
        let entry = Entry(address: url.absoluteString, etag: etag, lastModified: lastModified, checkedAt: checkedAt)
        guard let metadata = try? JSONEncoder().encode(entry),
              let old = try? JSONEncoder().encode(record.entry),
              (try? metadata.write(to: metadataURL(key), options: .atomic)) != nil else { return }
        record.entry = entry
        record.bytes += metadata.count - old.count
        totalBytes += metadata.count - old.count
        index[key] = record
        makeRoom(for: record.bytes, replacing: record.bytes, key: key)
    }

    /// Gives the version of the stored bytes, or nil when the disk has no file for the address.
    mutating func version(of url: URL, kind: CoverRequest.Kind = .original) -> UInt64? {
        readFolder()
        guard let record = index[Self.key(url, kind: kind)], record.entry.address == url.absoluteString else { return nil }
        return record.version
    }

    mutating func remove(_ url: URL, kind: CoverRequest.Kind = .original) {
        readFolder()
        let key = Self.key(url, kind: kind)
        guard index[key]?.entry.address == url.absoluteString else { return }
        removeKey(key)
    }

    private mutating func makeRoom(for bytes: Int, replacing oldBytes: Int, key: String) {
        while totalBytes - oldBytes > maximumBytes - bytes, let oldest = index.filter({ $0.key != key }).min(by: {
            if $0.value.usedAt == $1.value.usedAt { return $0.key < $1.key }
            return $0.value.usedAt < $1.value.usedAt
        }) {
            removeKey(oldest.key)
        }
    }

    private mutating func readFolder() {
        guard !didReadFolder else { return }
        didReadFolder = true
        let manager = FileManager.default
        guard let files = try? manager.contentsOfDirectory(at: folder,
                  includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey]) else { return }
        let names = Set(files.map(\.lastPathComponent))
        for file in files {
            let key = file.deletingPathExtension().lastPathComponent
            if file.pathExtension == "data" {
                if !names.contains(key + ".json") { try? manager.removeItem(at: file) }
                continue
            }
            guard file.pathExtension == "json" else { continue }
            guard names.contains(key + ".data"),
                  let metadata = try? Data(contentsOf: file),
                  let entry = try? JSONDecoder().decode(Entry.self, from: metadata),
                  let attributes = try? dataURL(key).resourceValues(forKeys: [.fileSizeKey, .contentModificationDateKey]),
                  let size = attributes.fileSize else {
                removeKey(key)
                continue
            }
            let bytes = size + metadata.count
            lastVersion += 1
            index[key] = Record(entry: entry, bytes: bytes, version: lastVersion,
                                usedAt: attributes.contentModificationDate ?? .distantPast)
            totalBytes += bytes
        }
    }

    private mutating func removeKey(_ key: String) {
        if let old = index.removeValue(forKey: key) { totalBytes -= old.bytes }
        try? FileManager.default.removeItem(at: dataURL(key))
        try? FileManager.default.removeItem(at: metadataURL(key))
    }

    private func dataURL(_ key: String) -> URL { folder.appendingPathComponent(key + ".data") }
    private func metadataURL(_ key: String) -> URL { folder.appendingPathComponent(key + ".json") }

    // Two FNV-1a streams give a stable 128-bit filename without a platform framework.
    static func key(_ url: URL, kind: CoverRequest.Kind = .original) -> String {
        var first: UInt64 = 0xcbf29ce484222325
        var second: UInt64 = 0x84222325cbf29ce4
        for byte in url.absoluteString.utf8 {
            first = (first ^ UInt64(byte)) &* 0x100000001b3
            second = (second ^ UInt64(byte)) &* 0x100000001b3
        }
        let key = String(format: "%016llx%016llx", first, second)
        return kind == .copy ? "copy-" + key : key
    }
}
