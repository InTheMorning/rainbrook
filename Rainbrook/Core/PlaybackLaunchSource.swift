import Foundation
import MusicIndexFFI

/// Stores the last source in the queue folder (ADR 0034 §Persistence).
/// musicindex-lib reads and writes the bytes and holds the launch rule.
public actor PlaybackLaunchSourceFileStore {
    private let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    /// A missing file or a bad file gives the queue.
    public func load() async -> LastSource {
        lastSourceRead(bytes: try? Data(contentsOf: fileURL))
    }

    public func save(_ source: LastSource) async {
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? lastSourceJson(source: source).write(to: fileURL, options: .atomic)
    }
}
