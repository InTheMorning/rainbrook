#if os(iOS)
import Foundation
import Dispatch
import Combine
import os
import MusicIndexFFI
import RainbrookCore

@MainActor
final class DownloadModel: ObservableObject {
    static let shared = DownloadModel(cache: AudioCachePlayback.shared.cache)
    static let sessionIdentifier = (Bundle.main.bundleIdentifier ?? "org.musicindex.rainbrook") + ".downloads"

    @Published private var revision: UInt64 = 0

    private struct Transfer {
        let job: DownloadJob
        let needsUnmetered: Bool
        var rangeTasks = 0
        var mayWait = true
        var useFullDownload = false
        var work: Task<Void, Never>?
    }

    private let model: MusicIndexFFI.DownloadModel
    private let cache: AudioCache?
    private let store = DownloadStore.standard
    private var tasks: [String: URLSessionTask] = [:]
    private var transfers: [String: Transfer] = [:]
    private var recovered = false
    private var assembling: Set<String> = []
    private var backgroundEventsPending = false
    private var wake: Task<Void, Never>?
    private var backgroundEventsFinished = false
    private var backgroundWaiter: CheckedContinuation<Void, Never>?
    private let delegate: DownloadSessionDelegate
    private var session: URLSession!
    private var network: DownloadNetwork?

    private static var now: UInt64 { UInt64(ProcessInfo.processInfo.systemUptime * 1000) }

    init(cache: AudioCache?) {
        self.cache = cache
        let model = MusicIndexFFI.DownloadModel()
        self.model = model
        delegate = DownloadSessionDelegate(model: model, cache: cache)
        delegate.owner = self
        Task { [weak self] in
            for await path in NetworkPathMonitor().summaries() {
                guard let self else { return }
                let kind = path.downloadNetwork
                guard network != kind else { continue }
                network = kind
                if session != nil { send(.network(network: kind, nowMs: Self.now)) }
            }
        }
    }

    func launch(podcastGuids: [String]) {
        guard session == nil else { return }
        send(.explicitItems(show: SavedCatalogFilter.shared.showExplicit, nowMs: Self.now))
        setSettings(DownloadSettingsStore().settings)
        if let network { send(.network(network: network, nowMs: Self.now)) }
        setPaused(true)
        send(.launch(queue: store.readQueueBytes(), pendingDeletions: store.readPendingDeletionsBytes(),
                     downloaded: Array(store.downloadedTrackGuids()), podcastGuids: podcastGuids))
        let configuration = URLSessionConfiguration.background(withIdentifier: Self.sessionIdentifier)
        configuration.allowsConstrainedNetworkAccess = false
        configuration.allowsCellularAccess = true
        configuration.sessionSendsLaunchEvents = true
        session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        Task {
            let existing = await session.allTasks
            var recoveredTasks: [ExistingTask] = transfers.map { id, transfer in
                ExistingTask(trackGuid: transfer.job.trackGuid, taskId: id, live: true)
            }
            for task in existing {
                let info = DownloadRequestInfo(task)
                if transfers[info.id] != nil { continue }
                tasks[info.id] = task
                recoveredTasks.append(ExistingTask(trackGuid: info.description?.trackGuid, taskId: info.id,
                    live: task.state != .canceling && task.state != .completed))
            }
            recovered = true
            send(.recovered(tasks: recoveredTasks, nowMs: Self.now))
            deliverBackgroundEvents()
        }
        observeExplicitSetting()
    }

    func setSettings(_ settings: DownloadSettings) {
        send(.settings(settings: settings, nowMs: Self.now))
    }

    func setPaused(_ paused: Bool) {
        send(paused ? .appPaused(nowMs: Self.now) : .appResumed(nowMs: Self.now))
    }

    private func observeExplicitSetting() {
        var (filter, changes) = SavedCatalogFilter.shared.subscription()
        Task { [weak self] in
            for await next in changes {
                let changed = next.showExplicit != filter.showExplicit
                filter = next
                if changed { self?.send(.explicitItems(show: next.showExplicit, nowMs: Self.now)) }
            }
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
        backgroundEventsPending = true
        deliverBackgroundEvents()
    }

    private func deliverBackgroundEvents() {
        guard recovered, backgroundEventsPending, assembling.isEmpty else { return }
        backgroundEventsPending = false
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

    func waitReason(trackGuid: String) -> String? {
        model.waitReason(trackGuid: trackGuid, language: appLanguage)
    }

    func releaseWaitReason(trackGuids: some Sequence<String>) -> String? {
        model.releaseWaitReason(trackGuids: Array(trackGuids), language: appLanguage)
    }

    func stop(_ guids: Set<String>) { send(.stop(trackGuids: Array(guids), nowMs: Self.now)) }

    /// The model keeps a new fraction only when the rounded percent changes. The screens draw again only then.
    private func progress(guid: String, taskID: String, fraction: Double?) {
        let before = model.trackState(trackGuid: guid, inLibrary: true)
        run(delegate.update(.progress(trackGuid: guid, taskId: taskID, fraction: fraction)))
        if model.trackState(trackGuid: guid, inLibrary: true) != before { revision &+= 1 }
    }

    func canDownload(_ guid: String, isExplicit: Bool) -> Bool {
        playBlock(isExplicit: isExplicit) == nil && model.canDownload(trackGuid: guid)
    }
    func canDownload(_ track: LibraryTrack) -> Bool { canDownload(track.trackGuid, isExplicit: track.isExplicit) }
    func hasDownload(_ guid: String) -> Bool { model.hasDownload(trackGuid: guid) }
    func downloadsToRemove(trackGuids: some Sequence<String>) -> Set<String> {
        model.downloadsToRemove(trackGuids: trackGuids)
    }
    func playsFromFile(_ guid: String) -> Bool { model.playsFromFile(trackGuid: guid) }

    func enqueue(_ tracks: [LibraryTrack]) { send(.enqueue(jobs: downloadJobs(tracks), nowMs: Self.now)) }

    func add(_ addition: LibraryAddition, number: UInt64, changedLibrary: Bool, earlierTracks: Set<String>) {
        let jobs = addition.jobs(model: model, changedLibrary: changedLibrary, earlierTracks: earlierTracks)
        if let event = addition.downloadEvent(number: number, jobs: jobs, nowMs: Self.now) { send(event) }
    }
    func batchCount(number: UInt64) -> UInt32 { model.batchCount(undo: number) }
    func laterDownloads(number: UInt64) -> [String] { model.laterDownloads(undo: number) }
    func undoBatch(number: UInt64, keep: [String]) {
        send(.undoEnqueueBatch(undo: number, keep: keep, nowMs: Self.now))
    }

    func markForDeletion(_ guids: Set<String>) { send(.markForDeletion(trackGuids: Array(guids), nowMs: Self.now)) }
    func keep(_ guids: Set<String>) { send(.keep(trackGuids: Array(guids), nowMs: Self.now)) }
    func commit(_ guids: Set<String>) { send(.commit(trackGuids: Array(guids), nowMs: Self.now)) }
    func cancelAndDelete(_ guids: Set<String>) { send(.cancelAndDelete(trackGuids: Array(guids), nowMs: Self.now)) }

    fileprivate func progress(_ info: DownloadRequestInfo, status: Int?, written: Int64, expected: Int64) {
        guard let description = info.description, tasks[info.id]?.taskIdentifier == info.sessionID else { return }
        let fraction: Double?
        if status == 200 || description.rangeTasks == 0 {
            fraction = expected > 0 ? Double(written) / Double(expected) : nil
        } else if let request = info.range, let end = request.end, let snapshot = cache?.snapshot(of: request.url) {
            let count = min(max(0, Int(clamping: written)), end + 1 - request.start)
            fraction = CachedDownload.progress(snapshot, received: request.start..<(request.start + count))
        } else {
            fraction = nil
        }
        progress(guid: description.trackGuid, taskID: info.id, fraction: fraction)
    }

    fileprivate func finished(_ info: DownloadRequestInfo, result: DownloadTransferResult) {
        guard let description = info.description else { return }
        if recovered && tasks[info.id]?.taskIdentifier != info.sessionID { return }
        tasks.removeValue(forKey: info.id)
        switch result {
        case .complete(let outcome):
            completed(guid: description.trackGuid, taskID: info.id, outcome: outcome)
        case .continueDownload(let job, let useFullDownload):
            guard model.mayStore(trackGuid: description.trackGuid, taskId: info.id) else { return }
            transfers[info.id] = Transfer(job: job, needsUnmetered: description.needsUnmetered, rangeTasks: description.rangeTasks,
                                         mayWait: false, useFullDownload: useFullDownload)
            if recovered { resume(info.id) }
        }
    }

    private func completed(guid: String, taskID: String, outcome: DownloadOutcome) {
        transfers.removeValue(forKey: taskID)
        send(.completed(trackGuid: guid, taskId: taskID, outcome: outcome, nowMs: Self.now))
    }

    private func send(_ event: DownloadEvent) {
        revision &+= 1
        run(delegate.update(event))
    }

    private func run(_ effects: [DownloadEffect]) {
        runDownloadEffects(effects, nowMs: { Self.now }, start: { start($0, needsUnmetered: $1) }, perform: { perform($0) },
                           update: { delegate.update($0) })
    }

    private func start(_ job: DownloadJob, needsUnmetered: Bool) -> String? {
        guard let url = URL(string: job.audioUrl), ["http", "https"].contains(url.scheme?.lowercased()) else {
            return nil
        }
        let id = UUID().uuidString
        transfers[id] = Transfer(job: job, needsUnmetered: needsUnmetered)
        return id
    }

    private func resume(_ id: String) {
        if let task = tasks[id] {
            task.resume()
            return
        }
        guard let transfer = transfers[id], let url = URL(string: transfer.job.audioUrl) else { return }
        let state = cache?.downloadState(of: url)
        switch CachedDownload.next(state?.snapshot, rangeTasks: transfer.rangeTasks,
                                   mayWait: transfer.mayWait && state?.mayWait == true,
                                   useFullDownload: transfer.useFullDownload) {
        case .full:
            progress(guid: transfer.job.trackGuid, taskID: id, fraction: nil)
            request(id, transfer: transfer, url: url, range: nil, rangeTasks: 0)
        case .store(let generation):
            progress(guid: transfer.job.trackGuid, taskID: id, fraction: 1)
            storeCached(id, job: transfer.job, url: url, generation: generation)
        case .wait:
            if let snapshot = state?.snapshot {
                progress(guid: transfer.job.trackGuid, taskID: id, fraction: CachedDownload.progress(snapshot))
            }
            transfers[id]?.work = Task { [weak self] in
                do { try await Task.sleep(for: .seconds(1)) }
                catch { return }
                self?.resume(id)
            }
        case .range(let range):
            if let snapshot = state?.snapshot {
                progress(guid: transfer.job.trackGuid, taskID: id, fraction: CachedDownload.progress(snapshot))
            }
            request(id, transfer: transfer, url: url, range: range, rangeTasks: transfer.rangeTasks + 1)
        }
    }

    private func request(_ id: String, transfer: Transfer, url: URL, range: Range<Int>?, rangeTasks: Int) {
        guard let uuid = UUID(uuidString: id) else { return }
        let description = DownloadTaskDescription(trackGuid: transfer.job.trackGuid, id: uuid, rangeTasks: rangeTasks,
                                                  needsUnmetered: transfer.needsUnmetered)
        let request = description.request(url: url, range: range) { request, allowed in
            request.allowsExpensiveNetworkAccess = allowed
        }
        let task = session.downloadTask(with: request)
        task.taskDescription = description.encoded
        tasks[id] = task
        task.resume()
    }

    private func storeCached(_ id: String, job: DownloadJob, url: URL, generation: UInt64) {
        assembling.insert(id)
        let delegate = self.delegate
        transfers[id]?.work = Task { [weak self] in
            let copy = Task.detached { delegate.storeCached(job, id: id, url: url, generation: generation) }
            let outcome = await withTaskCancellationHandler {
                await copy.value
            } onCancel: {
                copy.cancel()
            }
            guard let self else { return }
            assembling.remove(id)
            defer { deliverBackgroundEvents() }
            guard !Task.isCancelled, transfers[id] != nil else { return }
            if let outcome {
                completed(guid: job.trackGuid, taskID: id, outcome: outcome)
            } else {
                transfers[id]?.useFullDownload = true
                resume(id)
            }
        }
    }

    private func perform(_ effect: DownloadEffect) {
        switch effect {
        case .startDownload: break // `runDownloadEffects` gives each job to `start`.
        case .resumeTask(let id): resume(id)
        case .cancelTask(let id):
            transfers.removeValue(forKey: id)?.work?.cancel()
            tasks.removeValue(forKey: id)?.cancel()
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

private struct DownloadRequestInfo: Sendable {
    let description: DownloadTaskDescription?
    let sessionID: Int
    let url: URL?
    let range: AudioLoadRequest?

    var id: String { description?.taskID ?? String(sessionID) }

    init(_ task: URLSessionTask) {
        sessionID = task.taskIdentifier
        description = DownloadTaskDescription(task.taskDescription, sessionID: task.taskIdentifier)
        url = task.originalRequest?.url
        let header = task.originalRequest?.value(forHTTPHeaderField: "Range")
        if (description?.rangeTasks ?? 0) > 0, let url, let header, header.hasPrefix("bytes=") {
            let bounds = header.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
            if bounds.count == 2, let start = Int(bounds[0]), let end = Int(bounds[1]),
               start >= 0, end >= start, end < Int.max {
                range = AudioLoadRequest(url: url, start: start, end: end)
                return
            }
        }
        range = nil
    }
}

private enum DownloadTransferResult: Sendable {
    case complete(DownloadOutcome)
    case continueDownload(DownloadJob, useFullDownload: Bool)
}

private final class DownloadSessionDelegate: NSObject, URLSessionDownloadDelegate {
    @MainActor weak var owner: DownloadModel?

    private let access: OSAllocatedUnfairLock<MusicIndexFFI.DownloadModel>
    private let cache: AudioCache?

    init(model: MusicIndexFFI.DownloadModel, cache: AudioCache?) {
        access = OSAllocatedUnfairLock(initialState: model)
        self.cache = cache
        super.init()
    }

    // The lock keeps model updates and file storage in sequence.
    func update(_ event: DownloadEvent) -> [DownloadEffect] {
        access.withLock { $0.update(event: event) }
    }

    private func store(_ location: URL, job: DownloadJob, id: String, url: URL) -> DownloadOutcome {
        let stored = access.withLock { model in
            guard model.mayStore(trackGuid: job.trackGuid, taskId: id) else { return false }
            return (try? DownloadStore.standard.store(location, job: job)) != nil
        }
        if stored { cache?.removeAfterDownload(url) }
        return stored ? .stored : .failed(status: nil, retryAfter: nil)
    }

    func storeCached(_ job: DownloadJob, id: String, url: URL, generation: UInt64) -> DownloadOutcome? {
        let location = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: location) }
        guard let cache, (try? cache.writeDownload(url, generation: generation, to: location)) != nil else {
            return nil
        }
        return store(location, job: job, id: id, url: url)
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        let info = DownloadRequestInfo(downloadTask)
        let status = (downloadTask.response as? HTTPURLResponse)?.statusCode
        DispatchQueue.main.async {
            self.owner?.progress(info, status: status, written: totalBytesWritten, expected: totalBytesExpectedToWrite)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let info = DownloadRequestInfo(downloadTask)
        let result = result(at: location, info: info, response: downloadTask.response as? HTTPURLResponse)
        DispatchQueue.main.async { self.owner?.finished(info, result: result) }
    }

    private func result(
        at location: URL, info: DownloadRequestInfo, response: HTTPURLResponse?
    ) -> DownloadTransferResult {
        let failure = DownloadOutcome.failed(status: response.map { UInt16(clamping: $0.statusCode) },
                                             retryAfter: response?.value(forHTTPHeaderField: "Retry-After"))
        guard let description = info.description, let url = info.url, let response else { return .complete(failure) }
        // This job only stores the file, and the model already let its task start.
        let job = DownloadJob(isExplicit: false, feedGuid: "", trackGuid: description.trackGuid, audioUrl: url.absoluteString,
                              candidates: TrackSources.candidates(audioURL: url.absoluteString), source: 0, group: nil)
        let status = response.statusCode
        if status == 200 || (description.rangeTasks == 0 && (201...299).contains(status) && status != 206) {
            let outcome = store(location, job: job, id: info.id, url: url)
            return .complete(outcome == .stored ? outcome : failure)
        }
        guard response.statusCode == 206, let range = info.range else { return .complete(failure) }
        let headers = AudioLoadResponse(status: response.statusCode,
            contentRange: response.value(forHTTPHeaderField: "Content-Range"),
            contentType: response.value(forHTTPHeaderField: "Content-Type"),
            contentEncoding: response.value(forHTTPHeaderField: "Content-Encoding"),
            etag: response.value(forHTTPHeaderField: "ETag"),
            lastModified: response.value(forHTTPHeaderField: "Last-Modified"))
        let mayStore = access.withLock { $0.mayStore(trackGuid: description.trackGuid, taskId: info.id) }
        guard mayStore else { return .complete(failure) }
        switch cache?.addDownloadPart(location, request: range, response: headers) ?? .unavailable {
        case .joined: return .continueDownload(job, useFullDownload: false)
        case .differentFile, .unavailable: return .continueDownload(job, useFullDownload: true)
        case .invalid: return .complete(failure)
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        DispatchQueue.main.async { self.owner?.finishedBackgroundEvents() }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        guard let error else { return }
        let failure = error as NSError
        guard failure.domain != NSURLErrorDomain || failure.code != NSURLErrorCancelled else { return }
        let info = DownloadRequestInfo(task)
        DispatchQueue.main.async {
            self.owner?.finished(info, result: .complete(.failed(status: nil, retryAfter: nil)))
        }
    }
}
#endif
