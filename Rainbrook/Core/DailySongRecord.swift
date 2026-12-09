import Foundation
import MusicIndexFFI

/// The song identities that received an auto-boost on one local day (ADR 0047 §The limits).
public struct DailySongRecord: Codable, Equatable, Sendable {
    public private(set) var day: String?
    private var identities: Set<String>

    public init() {
        day = nil
        identities = []
    }

    /// Gives the identity from `feedGuid` and `itemGuid`, or nil when either value is absent.
    public static func songIdentity(of payload: RelayValuePayload) -> String? {
        guard let feedGuid = payload.feedGuid, !feedGuid.isEmpty,
              let itemGuid = payload.itemGuid, !itemGuid.isEmpty else { return nil }
        return "\(feedGuid) \(itemGuid)"
    }

    /// True when this record has the identity on the given day.
    public func contains(_ identity: String, on day: String) -> Bool {
        self.day == day && identities.contains(identity)
    }

    /// Adds the identity and clears earlier identities when the day changes.
    public mutating func insert(_ identity: String, on day: String) {
        if self.day != day {
            self.day = day
            identities = []
        }
        identities.insert(identity)
    }
}

/// Stores the daily song record in a JSON file.
public actor DailySongRecordFileStore {
    private let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// A missing file or a bad file gives an empty record.
    public func load() async -> DailySongRecord {
        guard let data = try? Data(contentsOf: fileURL),
              let record = try? JSONDecoder().decode(DailySongRecord.self, from: data) else {
            return DailySongRecord()
        }
        return record
    }

    /// Writes the record as one atomic write. A write error does not throw.
    public func save(_ record: DailySongRecord) async {
        guard let data = try? JSONEncoder().encode(record) else { return }
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}
