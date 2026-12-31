import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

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
    public let needsUnmetered: Bool

    public init(trackGuid: String, id: UUID, rangeTasks: Int, needsUnmetered: Bool = false) {
        self.trackGuid = trackGuid
        taskID = id.uuidString
        self.rangeTasks = rangeTasks
        self.needsUnmetered = needsUnmetered
    }

    public init?(_ description: String?, sessionID: Int) {
        guard let description else { return nil }
        let fields = description.split(separator: "/", maxSplits: 3, omittingEmptySubsequences: false)
        let version = fields.first
        if fields.count == 4, version == "rb-download-v1" || version == "rb-download-unmetered-v1",
           let id = UUID(uuidString: String(fields[1])), let count = Int(fields[2]), (0...8).contains(count) {
            trackGuid = String(fields[3])
            taskID = id.uuidString
            rangeTasks = count
            needsUnmetered = version == "rb-download-unmetered-v1"
        } else {
            trackGuid = description
            taskID = String(sessionID)
            rangeTasks = 0
            needsUnmetered = false
        }
    }

    public var encoded: String {
        let version = needsUnmetered ? "rb-download-unmetered-v1" : "rb-download-v1"
        return "\(version)/\(taskID)/\(rangeTasks)/\(trackGuid)"
    }

    public func request(
        url: URL, range: Range<Int>?, setAllowsExpensiveNetworkAccess: (inout URLRequest, Bool) -> Void
    ) -> URLRequest {
        var request = URLRequest(url: url)
        setAllowsExpensiveNetworkAccess(&request, !needsUnmetered)
        if let range {
            request.setValue("bytes=\(range.lowerBound)-\(range.upperBound - 1)", forHTTPHeaderField: "Range")
            request.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        }
        return request
    }
}
