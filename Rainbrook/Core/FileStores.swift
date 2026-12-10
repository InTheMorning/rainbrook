import Foundation

/// ADR 0044 items 4 and 38: reads and writes a JSON file in Application Support.
public struct JSONFileStore<Value: Codable & Sendable>: Sendable {
    private let fileURL: URL
    private let empty: Value

    public init(fileURL: URL, empty: Value) {
        self.fileURL = fileURL
        self.empty = empty
    }

    public static func standard(name: String, empty: Value) -> JSONFileStore<Value> {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return JSONFileStore(fileURL: folder.appendingPathComponent("Rainbrook", isDirectory: true)
            .appendingPathComponent(name), empty: empty)
    }

    public func readBytes() -> Data? { try? Data(contentsOf: fileURL) }

    public func writeBytes(_ data: Data) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }

    public func read() -> Value {
        guard let data = try? Data(contentsOf: fileURL),
              let value = try? JSONDecoder().decode(Value.self, from: data) else {
            return empty
        }
        return value
    }

    public func write(_ value: Value) throws {
        let data = try JSONEncoder().encode(value)
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: fileURL, options: .atomic)
    }
}

/// Stores follows in one JSON file. ADR 0037 §Follows item 2.
public actor FollowFileStore {
    private let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// A missing file gives no bytes.
    public func load() async -> Data? { readBytes() }

    public nonisolated func readBytes() -> Data? { try? Data(contentsOf: fileURL) }

    public func save(_ data: Data) async { saveBytes(data) }

    /// Writes the bytes as one atomic file. A write error does not throw.
    public nonisolated func saveBytes(_ data: Data) {
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}

