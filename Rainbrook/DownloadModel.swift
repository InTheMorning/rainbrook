#if os(iOS)
import Foundation
import Combine
import os
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
final class DownloadModel: ObservableObject {
    static let shared = DownloadModel()
    static let sessionIdentifier = (Bundle.main.bundleIdentifier ?? "org.rainbrook.Rainbrook") + ".downloads"

    @Published private var queue: DownloadQueue
    @Published private var files: Set<String>
    @Published private var pending: Set<String> = []
    @Published private var fractions: [String: Double] = [:]
    private let store = DownloadStore.standard
    private var tasks: [String: URLSessionTask] = [:]
    private var wake: Task<Void, Never>?
    private var backgroundEventsFinished = false
    private var backgroundWaiter: CheckedContinuation<Void, Never>?
    private var ready = false
    private var earlyResults: [(String, Int, Bool, Double?)] = []
    private let delegate: DownloadSessionDelegate
    private var session: URLSession!

    private init() {
        var restored = store.readQueue()
        let deletions = store.readPendingDeletions()
        delegate = DownloadSessionDelegate(deletions: deletions)
        restored.cancel(trackGuids: deletions)
        queue = restored
        store.delete(trackGuids: deletions)
        try? store.writePendingDeletions([])
        files = store.downloadedTrackGuids()
        let configuration = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        configuration.allowsConstrainedNetworkAccess = false
        configuration.allowsCellularAccess = true
        configuration.sessionSendsLaunchEvents = true
        session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        Task {
            let existing = await session.allTasks
            for task in existing {
                if let guid = task.taskDescription, queue.state(trackGuid: guid) == .running,
                   task.state != .canceling, task.state != .completed {
                    tasks[guid] = task
                    task.resume()
                } else {
                    delegate.cancel(taskID: task.taskIdentifier)
                    task.cancel()
                }
            }
            for (guid, taskID, succeeded, retryAfter) in earlyResults {
                completed(guid: guid, taskID: taskID, succeeded: succeeded, retryAfter: retryAfter, recovering: true)
            }
            earlyResults.removeAll()
            queue.requeueRunning(except: Set(tasks.keys))
            ready = true
            advance()
        }
    }

    func handleBackgroundEvents() async {
        if backgroundEventsFinished {
            backgroundEventsFinished = false
            return
        }
        await withCheckedContinuation { backgroundWaiter = $0 }
    }

    fileprivate func finishedBackgroundEvents() {
        if let waiter = backgroundWaiter {
            backgroundWaiter = nil
            waiter.resume()
        } else {
            backgroundEventsFinished = true
        }
    }

    func state(trackGuid: String, library: LibraryModel) -> LibraryItemState {
        let inLibrary = library.contents.contains(trackGuid: trackGuid)
        return LibraryItemState.track(inLibrary: inLibrary,
                                      hasFile: !pending.contains(trackGuid) && files.contains(trackGuid),
                                      job: pending.contains(trackGuid) ? nil : queue.state(trackGuid: trackGuid),
                                      fraction: fractions[trackGuid])
    }

    func state(release: LibraryRelease, library: LibraryModel) -> LibraryItemState {
        LibraryItemState.release(inLibrary: library.contents.contains(feedGuid: release.feedGuid),
                                 tracks: release.tracks.map { state(trackGuid: $0.trackGuid, library: library) })
    }

    func stop(_ guids: Set<String>) {
        cancelAndDelete(Set(guids.filter {
            let state = queue.state(trackGuid: $0)
            return state == .queued || state == .running
        }))
    }

    fileprivate func progress(guid: String, taskID: Int, fraction: Double?) {
        guard tasks[guid]?.taskIdentifier == taskID, queue.state(trackGuid: guid) == .running else { return }
        if let fraction {
            let percent = (fraction * 100).rounded()
            if fractions[guid].map({ ($0 * 100).rounded() }) != percent { fractions[guid] = fraction }
        } else if fractions[guid] != nil { fractions.removeValue(forKey: guid) }
    }

    func canDownload(_ guid: String) -> Bool {
        !files.contains(guid) && queue.state(trackGuid: guid) != .queued && queue.state(trackGuid: guid) != .running
    }

    func hasDownload(_ guid: String) -> Bool {
        !pending.contains(guid) && (files.contains(guid) || queue.state(trackGuid: guid) != nil)
    }

    func enqueue(_ tracks: [LibraryTrack]) -> Set<String> {
        let jobs = tracks.filter { canDownload($0.trackGuid) }.map(DownloadJob.init(track:))
        queue.enqueue(jobs)
        advance()
        return Set(jobs.map(\.trackGuid))
    }

    func markForDeletion(_ guids: Set<String>) {
        pending.formUnion(guids)
        try? store.writePendingDeletions(pending)
    }

    func keep(_ message: ActionMessage) {
        pending.subtract(message.deleteOnClear)
        try? store.writePendingDeletions(pending)
    }

    func commit(_ message: ActionMessage) {
        let guids = pending.intersection(message.deleteOnClear)
        cancelAndDelete(guids)
        pending.subtract(guids)
        try? store.writePendingDeletions(pending)
    }

    func cancelAndDelete(_ guids: Set<String>) {
        delegate.block(trackGuids: guids)
        for guid in guids {
            fractions.removeValue(forKey: guid)
            if let task = tasks.removeValue(forKey: guid) {
                delegate.cancel(taskID: task.taskIdentifier)
                task.cancel()
            }
        }
        queue.cancel(trackGuids: guids)
        store.delete(trackGuids: guids)
        files.subtract(guids)
        advance()
    }

    fileprivate func completed(
        guid: String, taskID: Int, succeeded: Bool, retryAfter: Double?, recovering: Bool = false
    ) {
        guard ready || recovering else {
            earlyResults.append((guid, taskID, succeeded, retryAfter))
            return
        }
        guard tasks[guid]?.taskIdentifier == taskID
                || (recovering && tasks[guid] == nil && queue.state(trackGuid: guid) == .running) else { return }
        tasks.removeValue(forKey: guid)
        fractions.removeValue(forKey: guid)
        if succeeded {
            queue.finished(trackGuid: guid)
            files.insert(guid)
        } else {
            queue.failed(trackGuid: guid, rateLimitSeconds: retryAfter, now: ProcessInfo.processInfo.systemUptime)
        }
        advance()
    }

    private func advance() {
        guard ready else { return }
        wake?.cancel()
        let now = ProcessInfo.processInfo.systemUptime
        let jobs = queue.start(now: now)
        for job in jobs {
            let task = session.downloadTask(with: job.audioURL)
            task.taskDescription = job.trackGuid
            delegate.allow(taskID: task.taskIdentifier, guid: job.trackGuid)
            tasks[job.trackGuid] = task
        }
        try? store.writeQueue(queue)
        for job in jobs { tasks[job.trackGuid]?.resume() }
        if let next = queue.nextStart(now: now) {
            wake = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(max(0, next - ProcessInfo.processInfo.systemUptime))) }
                catch { return }
                self?.advance()
            }
        }
    }
}

private final class DownloadSessionDelegate: NSObject, URLSessionDownloadDelegate {
    private struct FileAccess: Sendable {
        var blockedGuids: Set<String>
        var canceledTasks: Set<Int> = []
        var allowedTasks: [Int: String] = [:]
    }

    private let access: OSAllocatedUnfairLock<FileAccess>

    init(deletions: Set<String>) {
        access = OSAllocatedUnfairLock(initialState: FileAccess(blockedGuids: deletions))
        super.init()
    }

    func allow(taskID: Int, guid: String) {
        access.withLock { $0.allowedTasks[taskID] = guid }
    }

    func block(trackGuids: Set<String>) {
        access.withLock {
            $0.blockedGuids.formUnion(trackGuids)
            $0.allowedTasks = $0.allowedTasks.filter { !trackGuids.contains($0.value) }
        }
    }

    func cancel(taskID: Int) {
        // ADR 0044 item 33: prevent the canceled task from writing before the model deletes its file.
        _ = access.withLock { $0.canceledTasks.insert(taskID) }
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        guard let guid = downloadTask.taskDescription else { return }
        let fraction = totalBytesExpectedToWrite > 0
            ? min(1, max(0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))) : nil
        let taskID = downloadTask.taskIdentifier
        Task { @MainActor in DownloadModel.shared.progress(guid: guid, taskID: taskID, fraction: fraction) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let guid = downloadTask.taskDescription else { return }
        let response = downloadTask.response as? HTTPURLResponse
        var succeeded = false
        if let status = response?.statusCode, (200...299).contains(status), let url = downloadTask.originalRequest?.url {
            let job = DownloadJob(feedGuid: "", trackGuid: guid, audioURL: url)
            succeeded = access.withLock { state in
                let id = downloadTask.taskIdentifier
                guard !state.canceledTasks.contains(id),
                      !state.blockedGuids.contains(guid) || state.allowedTasks[id] == guid else { return false }
                return (try? DownloadStore.standard.store(location, job: job)) != nil
            }
        }
        let result = succeeded
        let retry = response?.statusCode == 429
            ? RetryAfter.seconds(header: response?.value(forHTTPHeaderField: "Retry-After")) : nil
        let taskID = downloadTask.taskIdentifier
        Task { @MainActor in
            DownloadModel.shared.completed(guid: guid, taskID: taskID, succeeded: result, retryAfter: retry)
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        Task { @MainActor in DownloadModel.shared.finishedBackgroundEvents() }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        guard let error, let guid = task.taskDescription else { return }
        let failure = error as NSError
        guard failure.domain != NSURLErrorDomain || failure.code != NSURLErrorCancelled else { return }
        let taskID = task.taskIdentifier
        Task { @MainActor in
            DownloadModel.shared.completed(guid: guid, taskID: taskID, succeeded: false, retryAfter: nil)
        }
    }
}
#endif
