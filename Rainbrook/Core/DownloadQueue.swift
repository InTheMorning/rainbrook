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

/// ADR 0044 items 15 and 16: the download state of a track or release.
public enum DownloadDisplay: Equatable, Sendable {
    case downloading, downloaded, failed
    case partly(downloaded: Int, of: Int)

    public var word: String {
        switch self {
        case .downloading: "Downloading"
        case .downloaded: "Downloaded"
        case .failed: "Download failed"
        case .partly(let downloaded, let total): "\(downloaded) of \(total)"
        }
    }

    public var pageWord: String {
        if case .partly = self { return "Partly downloaded" }
        return word
    }

    public static func track(hasFile: Bool, job: DownloadJobState?) -> DownloadDisplay? {
        switch job {
        case .queued, .running: .downloading
        case .failed: .failed
        case nil: hasFile ? .downloaded : nil
        }
    }

    public static func release(_ tracks: [DownloadDisplay?]) -> DownloadDisplay? {
        if tracks.contains(.downloading) { return .downloading }
        if tracks.contains(.failed) { return .failed }
        let downloaded = tracks.filter { $0 == .downloaded }.count
        guard downloaded > 0 else { return nil }
        return downloaded == tracks.count ? .downloaded : .partly(downloaded: downloaded, of: tracks.count)
    }
}
