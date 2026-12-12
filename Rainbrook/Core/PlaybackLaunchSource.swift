import Foundation

/// The last source that the listener started (ADR 0034 §Persistence).
public enum PlaybackLaunchSource: Codable, Equatable, Sendable {
    case queue
    case station(id: String)
    case liveItem(id: String)

    public static func shown(
        stored: PlaybackLaunchSource?, stationIDs: Set<String>, liveNowIDs: Set<String>?, queueHasCurrent: Bool
    ) -> PlaybackLaunchShown {
        switch stored {
        case .station(let id) where stationIDs.contains(id): return .station(id: id)
        case .liveItem(let id) where liveNowIDs?.contains(id) == true: return .liveItem(id: id)
        default: return queueHasCurrent ? .queueItem : .nothing
        }
    }
}

public enum PlaybackLaunchShown: Equatable, Sendable {
    case station(id: String)
    case liveItem(id: String)
    case queueItem
    case nothing
}

/// Stores the last source in the queue folder (ADR 0034 §Persistence).
public actor PlaybackLaunchSourceFileStore {
    private let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    public func load() async -> PlaybackLaunchSource? {
        guard let bytes = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(PlaybackLaunchSource.self, from: bytes)
    }

    public func save(_ source: PlaybackLaunchSource) async {
        guard let bytes = try? JSONEncoder().encode(source) else { return }
        let folder = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? bytes.write(to: fileURL, options: .atomic)
    }
}
