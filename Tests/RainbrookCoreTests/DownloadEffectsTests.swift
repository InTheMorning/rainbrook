import XCTest
import MusicIndexFFI
@testable import RainbrookCore

/// The sequence of the download effects with the crate model (docs/tasks/download-effects-task-001-sequence.md).
final class DownloadEffectsTests: XCTestCase {
    private let model = MusicIndexFFI.DownloadModel()
    private var events: [DownloadEvent] = []
    private var performed: [DownloadEffect] = []
    private var given: [DownloadEffect] = []

    private func job(_ guid: String, url: String) -> DownloadJob {
        DownloadJob(isExplicit: false, feedGuid: "feed-\(guid)", trackGuid: guid, audioUrl: url, candidates: [], source: 0, group: nil)
    }

    private func update(_ event: DownloadEvent) -> [DownloadEffect] {
        events.append(event)
        let effects = model.update(event: event)
        given += effects
        return effects
    }

    private func send(_ event: DownloadEvent) {
        runDownloadEffects(update(event), nowMs: { 0 }, start: { $0.audioUrl.hasPrefix("http") ? "task-" + $0.trackGuid : nil },
                           perform: { performed.append($0) }, update: update)
    }

    private func enqueue(_ jobs: [DownloadJob]) {
        // Each network can start a job, so the test needs no network event.
        let anyNetwork = DownloadTypeSettings(autoDownload: false, wifiOnly: false)
        send(.settings(settings: DownloadSettings(music: anyNetwork, podcasts: anyNetwork), nowMs: 0))
        send(.launch(queue: nil, pendingDeletions: nil, downloaded: [], podcastGuids: []))
        send(.recovered(tasks: [], nowMs: 0))
        events = []; performed = []; given = []
        send(.enqueue(jobs: jobs, nowMs: 0))
    }

    private func savedQueues(_ effects: [DownloadEffect]) -> [Data] {
        effects.compactMap { if case .saveQueue(let json) = $0 { json } else { nil } }
    }

    /// A URL that is not HTTP fails at once. The file must hold that failed try, because a restart reads the file.
    func testTheLastSavedQueueIsTheNewestQueue() throws {
        enqueue([job("bad", url: "ftp://example.org/bad.mp3"), job("good", url: "https://example.org/good.mp3")])
        let saved = savedQueues(performed)
        XCTAssertGreaterThan(saved.count, 1)
        XCTAssertEqual(saved.map { String(decoding: $0, as: UTF8.self) },
                       savedQueues(given).map { String(decoding: $0, as: UTF8.self) })
    }

    /// The crate asks for `TaskStarted` of each new task before the next different event.
    func testEachNewTaskIsReportedBeforeAFailure() {
        enqueue([job("bad", url: "ftp://example.org/bad.mp3"), job("good", url: "https://example.org/good.mp3")])
        XCTAssertEqual(events.dropFirst().prefix(3).map { event in
            switch event {
            case .taskStarted(let guid, _): "started \(guid)"
            case .completed(let guid, _, _, _): "completed \(guid)"
            default: "other"
            }
        }, ["started bad", "started good", "completed bad"])
        XCTAssertTrue(performed.contains(.resumeTask(taskId: "task-good")))
    }
}
