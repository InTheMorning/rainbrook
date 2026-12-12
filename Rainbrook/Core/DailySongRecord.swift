import Foundation
import MusicIndexFFI

/// Stores the daily song record in a JSON file.
public actor DailySongRecordFileStore {
    private let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// A missing file or a bad file gives an empty record.
    public func load() async -> DailySongRecord {
        guard let data = try? Data(contentsOf: fileURL) else {
            return DailySongRecord()
        }
        return DailySongRecord.read(bytes: data)
    }

    /// Writes the record as one atomic write. A write error does not throw.
    public func save(_ record: DailySongRecord) async {
        let data = Data(record.write())
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}
