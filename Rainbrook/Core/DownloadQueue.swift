import Foundation

/// ADR 0044 item 25: one track to download.
public struct DownloadJob: Codable, Equatable, Sendable, Identifiable {
    public var id: String { trackGuid }
    public let feedGuid: String
    public let trackGuid: String
    public let audioURL: URL

    public init(feedGuid: String, trackGuid: String, audioURL: URL) {
        self.feedGuid = feedGuid
        self.trackGuid = trackGuid
        self.audioURL = audioURL
    }

    public init(track: LibraryTrack) {
        self.init(feedGuid: track.feedGuid, trackGuid: track.trackGuid, audioURL: track.audioURL)
    }
}

public enum DownloadJobState: Codable, Equatable, Sendable { case queued, running, failed }

/// ADR 0044 items 26 and 30: the download sequence and the download tries.
public struct DownloadQueue: Codable, Equatable, Sendable {
    public static let maximumRunning = 3
    public static let maximumTries = 3

    private struct Entry: Codable, Equatable, Sendable {
        let job: DownloadJob
        var state: DownloadJobState = .queued
        var tries = 0
    }

    private var entries: [Entry] = []
    private var stoppedHosts: [String: Double] = [:]

    // The stop times use the uptime clock, which starts again at each start of the phone. Thus the file does not
    // keep them (ADR 0037 §The data source item 4).
    private enum CodingKeys: String, CodingKey { case entries }

    public init() {}

    public mutating func enqueue(_ jobs: [DownloadJob]) {
        for job in jobs {
            if let index = entries.firstIndex(where: { $0.job.id == job.id }) {
                if entries[index].state == .failed { entries[index] = Entry(job: job) }
            } else {
                entries.append(Entry(job: job))
            }
        }
    }

    public mutating func start(now: Double) -> [DownloadJob] {
        var running = entries.filter { $0.state == .running }
        var feeds = Set(running.map { $0.job.feedGuid })
        var started: [DownloadJob] = []
        for index in entries.indices {
            guard running.count < Self.maximumRunning else { break }
            let entry = entries[index]
            guard entry.state == .queued, !feeds.contains(entry.job.feedGuid),
                  !isStopped(entry.job, now: now) else { continue }
            entries[index].state = .running
            running.append(entries[index])
            feeds.insert(entry.job.feedGuid)
            started.append(entry.job)
        }
        return started
    }

    public mutating func finished(trackGuid: String) {
        entries.removeAll { $0.job.trackGuid == trackGuid }
    }

    public mutating func failed(trackGuid: String, rateLimitSeconds: Double?, now: Double) {
        guard let index = entries.firstIndex(where: { $0.job.trackGuid == trackGuid }),
              entries[index].state == .running else { return }
        entries[index].tries += 1
        entries[index].state = entries[index].tries >= Self.maximumTries ? .failed : .queued
        if let seconds = rateLimitSeconds, let host = entries[index].job.audioURL.host?.lowercased() {
            stoppedHosts[host] = max(stoppedHosts[host] ?? now, now + seconds)
        }
    }

    public mutating func cancel(trackGuids: Set<String>) {
        entries.removeAll { trackGuids.contains($0.job.trackGuid) }
    }

    public mutating func requeueRunning(except active: Set<String>) {
        for index in entries.indices where entries[index].state == .running && !active.contains(entries[index].job.id) {
            entries[index].state = .queued
        }
    }

    public func state(trackGuid: String) -> DownloadJobState? {
        entries.first { $0.job.trackGuid == trackGuid }?.state
    }

    public func nextStart(now: Double) -> Double? {
        stoppedHosts.values.filter { $0 > now }.min()
    }

    private func isStopped(_ job: DownloadJob, now: Double) -> Bool {
        guard let host = job.audioURL.host?.lowercased(), let until = stoppedHosts[host] else { return false }
        return now < until
    }
}

/// musicindex ADR 0126: one state for the Library and the download.
public enum LibraryItemState: Equatable, Sendable {
    case notInLibrary, inLibrary, queued
    case downloading(fraction: Double)
    case partly(downloaded: Int, of: Int)
    case downloaded, failed

    public enum ColorRole: Equatable, Sendable { case secondary, accent, warning }
    public enum Tap: Equatable, Sendable { case addToLibrary, more, stopDownload, retryDownload }

    public var symbol: String? {
        switch self {
        case .notInLibrary: "plus.circle"
        case .inLibrary: "checkmark.circle"
        case .queued: "circle.dashed"
        case .downloading, .partly: nil
        case .downloaded: "arrow.down.circle.fill"
        case .failed: "exclamationmark.circle"
        }
    }

    public var colorRole: ColorRole {
        switch self {
        case .notInLibrary: .secondary
        case .failed: .warning
        default: .accent
        }
    }

    public var tap: Tap {
        switch self {
        case .notInLibrary: .addToLibrary
        case .queued, .downloading: .stopDownload
        case .failed: .retryDownload
        default: .more
        }
    }

    public var word: String {
        switch self {
        case .notInLibrary: "Not in Library"
        case .inLibrary: "In Library"
        case .queued: "Queued"
        case .downloading(let fraction): "Downloading, \(Int((Self.bounded(fraction) * 100).rounded())) percent"
        case .partly(let downloaded, let total): "\(downloaded) of \(total) downloaded"
        case .downloaded: "Downloaded"
        case .failed: "Download failed"
        }
    }

    public var pageWord: String {
        switch self {
        case .notInLibrary: "Add to Library"
        case .partly: "Partly downloaded"
        case .downloading: "Downloading"
        default: word
        }
    }

    public static func track(
        inLibrary: Bool, hasFile: Bool, job: DownloadJobState?, fraction: Double?
    ) -> LibraryItemState {
        switch job {
        case .queued: .queued
        case .running: .downloading(fraction: bounded(fraction ?? 0))
        case .failed: .failed
        case nil: hasFile ? .downloaded : (inLibrary ? .inLibrary : .notInLibrary)
        }
    }

    public static func release(inLibrary: Bool, tracks: [LibraryItemState]) -> LibraryItemState {
        let downloaded = tracks.filter { $0 == .downloaded }.count
        let running = tracks.compactMap { state -> Double? in
            if case .downloading(let fraction) = state { return bounded(fraction) }
            return nil
        }
        if !running.isEmpty {
            return .downloading(fraction: (Double(downloaded) + running.reduce(0, +)) / Double(tracks.count))
        }
        if tracks.contains(.queued) { return .queued }
        if tracks.contains(.failed) { return .failed }
        if downloaded > 0 {
            return downloaded == tracks.count ? .downloaded : .partly(downloaded: downloaded, of: tracks.count)
        }
        return inLibrary ? .inLibrary : .notInLibrary
    }

    private static func bounded(_ fraction: Double) -> Double {
        fraction.isFinite ? min(1, max(0, fraction)) : 0
    }
}
