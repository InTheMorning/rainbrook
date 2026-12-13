import Foundation
import MusicIndexFFI

/// A store for the boost history (ADR 0047 §The history).
public protocol BoostHistoryStoring: Sendable {
    /// Loads the stored entries. A missing file gives an empty history.
    func load() async -> [BoostHistoryEntry]
    /// Adds the entry and gives the stored entries.
    func add(_ entry: BoostHistoryEntry) async -> [BoostHistoryEntry]
    /// Updates the entry with the same id and gives the stored entries.
    func update(_ entry: BoostHistoryEntry) async -> [BoostHistoryEntry]
}

/// Stores the lib history in the Application Support folder, off the main actor (ADR 0006).
public actor BoostHistoryFileStore: BoostHistoryStoring {
    private let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// True when the file exists but the store cannot read it. The store then does not write the file, so that no
    /// write replaces a history that the store did not read.
    private var writesBlocked = false

    public func load() async -> [BoostHistoryEntry] {
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
        guard let data = try? Data(contentsOf: fileURL) else {
            writesBlocked = true
            NSLog("Boost history read failed. The store does not write the file.")
            return []
        }
        let stored = boostReadHistory(bytes: data)
        if stored.entries.isEmpty, !stored.rewrite, data != boostWriteHistory(entries: []) {
            // The lib gives no entry and no rewrite for bytes that are not a history. Keep these bytes in a
            // second file before a write replaces them.
            keepUnreadableFile()
            return []
        }
        if stored.rewrite { write(stored.entries) }
        return stored.entries
    }

    /// Moves the file that the lib cannot read to `<name>.unreadable-<seconds>`. If the move fails, the store does
    /// not write the file.
    private func keepUnreadableFile() {
        let seconds = Int64(Date().timeIntervalSince1970)
        let kept = fileURL.deletingLastPathComponent()
            .appendingPathComponent(fileURL.lastPathComponent + ".unreadable-\(seconds)")
        do {
            try FileManager.default.moveItem(at: fileURL, to: kept)
            NSLog("Boost history file was not readable. It is kept as %@.", kept.lastPathComponent)
        } catch {
            writesBlocked = true
            NSLog("Boost history file was not readable and could not be kept: %@", error.localizedDescription)
        }
    }

    public func add(_ entry: BoostHistoryEntry) async -> [BoostHistoryEntry] {
        let entries = boostHistoryAdd(entries: await load(), entry: entry)
        write(entries)
        return entries
    }

    public func update(_ entry: BoostHistoryEntry) async -> [BoostHistoryEntry] {
        let entries = boostHistoryUpdate(entries: await load(), entry: entry)
        write(entries)
        return entries
    }

    /// Writes the lib bytes atomically. A write error does not stop a payment.
    private func write(_ entries: [BoostHistoryEntry]) {
        guard !writesBlocked else { return }
        guard let data = boostWriteHistory(entries: entries) else {
            NSLog("Boost history write failed: the lib could not encode the entries.")
            return
        }
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("Boost history write failed: %@", error.localizedDescription)
        }
    }
}
