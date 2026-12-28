#if os(iOS)
import Foundation
import Combine
import os
import MusicIndexFFI
import RainbrookCore

@MainActor
final class DownloadModel: ObservableObject {
    static let shared = DownloadModel()
    static let sessionIdentifier = (Bundle.main.bundleIdentifier ?? "org.musicindex.rainbrook") + ".downloads"

    @Published private var revision: UInt64 = 0

    private let model: MusicIndexFFI.DownloadModel
    private let store = DownloadStore.standard
    private var tasks: [String: URLSessionTask] = [:]
    private var wake: Task<Void, Never>?
    private var backgroundEventsFinished = false
    private var backgroundWaiter: CheckedContinuation<Void, Never>?
    private let delegate: DownloadSessionDelegate
    private var session: URLSession!

    private static var now: UInt64 { UInt64(ProcessInfo.processInfo.systemUptime * 1000) }

    private init() {
        let model = MusicIndexFFI.DownloadModel()
        self.model = model
        delegate = DownloadSessionDelegate(model: model)
        send(.launch(queue: store.readQueueBytes(), pendingDeletions: store.readPendingDeletionsBytes(),
                     downloaded: Array(store.downloadedTrackGuids())))
        let configuration = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        configuration.allowsConstrainedNetworkAccess = false
        configuration.allowsCellularAccess = true
        configuration.sessionSendsLaunchEvents = true
        session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        Task {
            let existing = await session.allTasks
            for task in existing { tasks[String(task.taskIdentifier)] = task }
            send(.recovered(tasks: existing.map {
                ExistingTask(trackGuid: $0.taskDescription, taskId: String($0.taskIdentifier),
                             live: $0.state != .canceling && $0.state != .completed)
            }, nowMs: Self.now))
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
        model.trackState(trackGuid: trackGuid, inLibrary: library.contains(trackGuid: trackGuid))
    }

    func state(release: LibraryRelease, library: LibraryModel) -> LibraryItemState {
        model.releaseState(inLibrary: library.contains(feedGuid: release.feedGuid), tracks: release.tracks.map {
            DownloadTrack(trackGuid: $0.trackGuid, inLibrary: library.contains(trackGuid: $0.trackGuid))
        })
    }

    func stop(_ guids: Set<String>) { send(.stop(trackGuids: Array(guids), nowMs: Self.now)) }

    /// The model keeps a new fraction only when the rounded percent changes. The screens draw again only then.
    fileprivate func progress(guid: String, taskID: Int, fraction: Double?) {
        let before = model.trackState(trackGuid: guid, inLibrary: true)
        run(delegate.update(.progress(trackGuid: guid, taskId: String(taskID), fraction: fraction)))
        if model.trackState(trackGuid: guid, inLibrary: true) != before { revision &+= 1 }
    }

    func canDownload(_ guid: String) -> Bool { model.canDownload(trackGuid: guid) }
    func hasDownload(_ guid: String) -> Bool { model.hasDownload(trackGuid: guid) }
    func playsFromFile(_ guid: String) -> Bool { model.playsFromFile(trackGuid: guid) }

    func enqueue(_ tracks: [LibraryTrack]) { send(.enqueue(jobs: downloadJobs(tracks), nowMs: Self.now)) }

    func add(_ addition: LibraryAddition, number: UInt64, starts: Bool) {
        if let event = addition.downloadEvent(number: number, starts: starts, nowMs: Self.now) { send(event) }
    }
    func batchCount(number: UInt64) -> UInt32 { model.batchCount(undo: number) }
    func laterDownloads(number: UInt64) -> [String] { model.laterDownloads(undo: number) }
    func undoBatch(number: UInt64, keep: [String]) {
        send(.undoEnqueueBatch(undo: number, keep: keep, nowMs: Self.now))
    }

    func markForDeletion(_ guids: Set<String>) { send(.markForDeletion(trackGuids: Array(guids))) }
    func keep(_ guids: Set<String>) { send(.keep(trackGuids: Array(guids))) }
    func commit(_ guids: Set<String>) { send(.commit(trackGuids: Array(guids), nowMs: Self.now)) }
    func cancelAndDelete(_ guids: Set<String>) { send(.cancelAndDelete(trackGuids: Array(guids), nowMs: Self.now)) }

    fileprivate func completed(guid: String, taskID: Int, outcome: DownloadOutcome) {
        tasks.removeValue(forKey: String(taskID))
        send(.completed(trackGuid: guid, taskId: String(taskID), outcome: outcome, nowMs: Self.now))
    }

    private func send(_ event: DownloadEvent) {
        revision &+= 1
        run(delegate.update(event))
    }

    private func run(_ effects: [DownloadEffect]) {
        for effect in effects {
            switch effect {
            case .startDownload(let job):
                // Register the task before another event can reach the model.
                // A URL that is not HTTP gets no task. The model counts a failed try for it.
                guard let url = URL(string: job.audioUrl), ["http", "https"].contains(url.scheme?.lowercased()) else {
                    let id = "unstarted-" + job.trackGuid
                    run(delegate.update(.taskStarted(trackGuid: job.trackGuid, taskId: id)))
                    run(delegate.update(.completed(trackGuid: job.trackGuid, taskId: id,
                                                   outcome: .failed(status: nil, retryAfter: nil), nowMs: Self.now)))
                    continue
                }
                let task = session.downloadTask(with: url)
                task.taskDescription = job.trackGuid
                tasks[String(task.taskIdentifier)] = task
                run(delegate.update(.taskStarted(trackGuid: job.trackGuid, taskId: String(task.taskIdentifier))))
            case .resumeTask(let id): tasks[id]?.resume()
            case .cancelTask(let id): tasks.removeValue(forKey: id)?.cancel()
            case .deleteFiles(let guids): store.delete(trackGuids: Set(guids))
            case .saveQueue(let json): try? store.writeQueueBytes(json)
            case .savePendingDeletions(let json): try? store.writePendingDeletionsBytes(json)
            case .wakeAt(let at):
                wake?.cancel()
                wake = Task { [weak self] in
                    let now = Self.now
                    let delay = at > now ? at - now : 0
                    do { try await Task.sleep(for: .milliseconds(delay)) }
                    catch { return }
                    self?.send(.wake(nowMs: Self.now))
                }
            }
        }
    }
}

private final class DownloadSessionDelegate: NSObject, URLSessionDownloadDelegate {
    private let access: OSAllocatedUnfairLock<MusicIndexFFI.DownloadModel>

    init(model: MusicIndexFFI.DownloadModel) {
        access = OSAllocatedUnfairLock(initialState: model)
        super.init()
    }

    // The lock keeps model updates and file storage in sequence.
    func update(_ event: DownloadEvent) -> [DownloadEffect] {
        access.withLock { $0.update(event: event) }
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        guard let guid = downloadTask.taskDescription else { return }
        let fraction = totalBytesExpectedToWrite > 0
            ? Double(totalBytesWritten) / Double(totalBytesExpectedToWrite) : nil
        let taskID = downloadTask.taskIdentifier
        Task { @MainActor in DownloadModel.shared.progress(guid: guid, taskID: taskID, fraction: fraction) }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let guid = downloadTask.taskDescription else { return }
        let response = downloadTask.response as? HTTPURLResponse
        var succeeded = false
        if let status = response?.statusCode, (200...299).contains(status), let url = downloadTask.originalRequest?.url {
            let job = DownloadJob(
                feedGuid: "", trackGuid: guid, audioUrl: url.absoluteString,
                candidates: TrackSources.candidates(audioURL: url.absoluteString), source: 0
            )
            succeeded = access.withLock { model in
                guard model.mayStore(trackGuid: guid, taskId: String(downloadTask.taskIdentifier)) else { return false }
                return (try? DownloadStore.standard.store(location, job: job)) != nil
            }
        }
        let outcome: DownloadOutcome = succeeded ? .stored : .failed(
            status: response.map { UInt16(clamping: $0.statusCode) },
            retryAfter: response?.value(forHTTPHeaderField: "Retry-After"))
        let taskID = downloadTask.taskIdentifier
        Task { @MainActor in DownloadModel.shared.completed(guid: guid, taskID: taskID, outcome: outcome) }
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
            DownloadModel.shared.completed(guid: guid, taskID: taskID, outcome: .failed(status: nil, retryAfter: nil))
        }
    }
}
#endif
