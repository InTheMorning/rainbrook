import Foundation

/// ADR 0037 §Follows item 3.
public struct Follow: Codable, Equatable, Hashable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case artistName
        case artistPublisher
        case playlist
        case curator
    }

    public let kind: Kind
    public let key: String
    public let name: String

    public init(kind: Kind, key: String, name: String) {
        self.kind = kind
        self.key = key
        self.name = name
    }
}

/// The follows of the listener, in the sequence that the listener added them.
public struct FollowList: Codable, Equatable, Sendable {
    public private(set) var follows: [Follow]

    public init(follows: [Follow] = []) {
        self.follows = follows
    }

    /// True when a follow has the same kind and key. The name does not count.
    public func contains(kind: Follow.Kind, key: String) -> Bool {
        follows.contains { $0.kind == kind && $0.key == key }
    }

    /// Adds a follow at the end. A duplicate kind and key changes nothing.
    public mutating func add(_ follow: Follow) {
        guard !contains(kind: follow.kind, key: follow.key) else { return }
        follows.append(follow)
    }

    /// Removes a follow with the given kind and key.
    public mutating func remove(kind: Follow.Kind, key: String) {
        follows.removeAll { $0.kind == kind && $0.key == key }
    }
}

/// Stores follows in one JSON file. ADR 0037 §Follows item 2.
public actor FollowFileStore {
    private let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// A missing file or a bad file gives an empty list.
    public func load() async -> FollowList {
        guard let data = try? Data(contentsOf: fileURL),
              let list = try? JSONDecoder().decode(FollowList.self, from: data) else {
            return FollowList()
        }
        return list
    }

    /// Writes the list as one atomic file. A write error does not throw.
    public func save(_ list: FollowList) async {
        guard let data = try? JSONEncoder().encode(list) else { return }
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
    }
}

/// ADR 0037 §Follows items 4 and 5.
public struct FollowedFeeds: Equatable, Sendable {
    public static let readInterval: Double = 3600
    public private(set) var feeds: [Follow: [String]] = [:]
    public private(set) var readAt: Double?

    public init() {}

    /// Gives all followed feed GUIDs, without duplicates.
    public var allFeeds: Set<String> {
        Set(feeds.values.joined())
    }

    /// True when no read occurred, or one hour has passed since the last full read.
    public func isDue(now: Double) -> Bool {
        guard let readAt else { return true }
        return now - readAt >= Self.readInterval
    }

    /// Reads each follow in sequence. A failed read keeps its earlier feeds (ADR 0037 §The data source item 6).
    /// A follow that is not in `list` loses its feeds, so the Live tab does not show them.
    public mutating func read(_ list: FollowList, client: MusicIndexClient, now: Double) async {
        let current = Set(list.follows)
        feeds = feeds.filter { current.contains($0.key) }
        var failed = false
        for follow in list.follows {
            if follow.kind == .playlist {
                feeds[follow] = [follow.key]
                continue
            }
            do {
                let values: [String]
                switch follow.kind {
                case .artistName:
                    let rows: [FeedSummaryRow] = try await client.all(.feedsByName(artistKey: follow.key), now: now)
                    values = rows.map(\.feedGuid)
                case .artistPublisher, .curator:
                    let feed: FeedResponse = try await client.object(.feed(guid: follow.key), now: now)
                    let rows = feed.publisher ?? []
                    values = [follow.key] + rows.compactMap { row in
                        guard row.direction == "publisher_to_music" || row.direction == "publisher_to_playlist" else { return nil }
                        return row.musicFeedGuid
                    }
                case .playlist:
                    values = [follow.key]
                }
                var unique: [String] = []
                for value in values where !unique.contains(value) { unique.append(value) }
                feeds[follow] = unique
            } catch {
                failed = true
            }
        }
        if !failed { readAt = now }
    }
}
