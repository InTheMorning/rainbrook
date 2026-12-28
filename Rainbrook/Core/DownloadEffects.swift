import MusicIndexFFI

/// Does the effects of one event in sequence. Then it reports each new task to the model, and does the effects of that
/// report after all earlier effects. Thus an older `saveQueue` cannot replace a newer one.
/// `start` makes a suspended task and gives its ID. It gives nil for a URL that gets no task, and the model then counts
/// a failed try.
public func runDownloadEffects(
    _ effects: [DownloadEffect], nowMs: () -> UInt64, start: (DownloadJob) -> String?,
    perform: (DownloadEffect) -> Void, update: (DownloadEvent) -> [DownloadEffect]
) {
    var effects = effects
    // The model needs `taskStarted` for each new task before a different event.
    var started: [(guid: String, taskID: String)] = []
    var failed: [(guid: String, taskID: String)] = []
    while true {
        for effect in effects {
            guard case .startDownload(let job) = effect else { perform(effect); continue }
            let id = start(job)
            let task = (guid: job.trackGuid, taskID: id ?? "unstarted-" + job.trackGuid)
            started.append(task)
            if id == nil { failed.append(task) }
        }
        if !started.isEmpty {
            let task = started.removeFirst()
            effects = update(.taskStarted(trackGuid: task.guid, taskId: task.taskID))
        } else if !failed.isEmpty {
            let task = failed.removeFirst()
            effects = update(.completed(trackGuid: task.guid, taskId: task.taskID,
                                        outcome: .failed(status: nil, retryAfter: nil), nowMs: nowMs()))
        } else {
            return
        }
    }
}
