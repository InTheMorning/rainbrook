import Foundation

public enum CachedDownload {
    public enum Step: Equatable, Sendable {
        case full
        case store(generation: UInt64)
        case wait
        case range(Range<Int>)
    }

    public static func next(
        _ snapshot: AudioCache.Snapshot?, rangeTasks: Int, mayWait: Bool, useFullDownload: Bool = false
    ) -> Step {
        guard !useFullDownload, let snapshot, !snapshot.loaded.isEmpty, snapshot.length <= 256 << 20 else {
            return .full
        }
        if snapshot.isComplete { return .store(generation: snapshot.generation) }
        if rangeTasks >= 8 { return .full }
        if mayWait { return .wait }

        var start = 0
        for range in snapshot.loaded {
            if start < range.lowerBound { return .range(start..<range.lowerBound) }
            start = range.upperBound
        }
        return .range(start..<snapshot.length)
    }

    public static func progress(_ snapshot: AudioCache.Snapshot, received: Range<Int>? = nil) -> Double {
        var loaded = IndexSet()
        for range in snapshot.loaded { loaded.insert(integersIn: range) }
        if let received { loaded.insert(integersIn: received.clamped(to: 0..<snapshot.length)) }
        return Double(loaded.count) / Double(snapshot.length)
    }
}

public struct DownloadTaskDescription: Equatable, Sendable {
    public let trackGuid: String
    public let taskID: String
    public let rangeTasks: Int

    public init(trackGuid: String, id: UUID, rangeTasks: Int) {
        self.trackGuid = trackGuid
        taskID = id.uuidString
        self.rangeTasks = rangeTasks
    }

    public init?(_ description: String?, sessionID: Int) {
        guard let description else { return nil }
        let fields = description.split(separator: "/", maxSplits: 3, omittingEmptySubsequences: false)
        if fields.count == 4, fields[0] == "rb-download-v1", let id = UUID(uuidString: String(fields[1])),
           let count = Int(fields[2]), (0...8).contains(count) {
            trackGuid = String(fields[3])
            taskID = id.uuidString
            rangeTasks = count
        } else {
            trackGuid = description
            taskID = String(sessionID)
            rangeTasks = 0
        }
    }

    public var encoded: String { "rb-download-v1/\(taskID)/\(rangeTasks)/\(trackGuid)" }
}

