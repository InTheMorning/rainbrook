import Foundation
import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class DownloadStoreTests: XCTestCase {
    private func withFolder(_ body: (URL, DownloadStore) throws -> Void) throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try body(folder, DownloadStore(folder: folder.appendingPathComponent("Downloads")))
    }

    private func temporary(_ folder: URL) throws -> URL {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(UUID().uuidString)
        try Data("audio".utf8).write(to: url)
        return url
    }

    func testStoreMovesSafeFileAndDeletesAcrossExtensions() throws {
        try withFolder { folder, store in
            let guid = "../track/音楽?%"
            let job = DownloadJob(isExplicit: false, feedGuid: "f", trackGuid: guid, audioUrl: "https://example.org/audio.aac", candidates: [], source: 0, group: nil)
            let source = try temporary(folder)
            let file = try store.store(source, job: job)
            XCTAssertFalse(FileManager.default.fileExists(atPath: source.path))
            XCTAssertEqual(file.deletingLastPathComponent().standardizedFileURL,
                           folder.appendingPathComponent("Downloads").standardizedFileURL)
            XCTAssertEqual(try Data(contentsOf: file), Data("audio".utf8))
            XCTAssertEqual(store.file(trackGuid: guid), file)
            XCTAssertEqual(store.downloadedTrackGuids(), [guid])
            #if !os(Linux)
            XCTAssertEqual(try file.deletingLastPathComponent().resourceValues(
                forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
            #endif
            let replacement = DownloadJob(isExplicit: false, feedGuid: "f", trackGuid: guid, audioUrl: "https://example.org/audio", candidates: [], source: 0, group: nil)
            let replaced = try store.store(temporary(folder), job: replacement)
            XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
            XCTAssertEqual(store.file(trackGuid: guid), replaced)
            _ = try store.store(temporary(folder), job: replacement)
            store.delete(trackGuids: [guid, "unknown"])
            XCTAssertNil(store.file(trackGuid: guid))
            XCTAssertTrue(store.downloadedTrackGuids().isEmpty)
        }
    }

    func testQueueAndPendingDeletionsPersistence() throws {
        try withFolder { _, store in
            let queue = DownloadQueue()
            queue.enqueue(jobs: [DownloadJob(isExplicit: false, feedGuid: "f", trackGuid: "t", audioUrl: "https://example.org/a",
                                             candidates: TrackSources.candidates(audioURL: "https://example.org/a"),
                                             source: 0, group: nil)])
            try store.writeQueue(queue)
            try store.writePendingDeletions(["t", "other"])
            XCTAssertEqual(store.readQueue().write(), queue.write())
            XCTAssertEqual(store.readPendingDeletions(), ["t", "other"])
            XCTAssertTrue(store.downloadedTrackGuids().isEmpty)
        }
    }

    func testStoredIPhoneDownloadFilesRoundTripWithoutLoss() throws {
        let queueJSON = #"""
        {"entries":[
          {"job":{"feedGuid":"feed-a","trackGuid":"queued",
                  "audioURL":"https://example.org/audio.mp3?token=example&part=1"},
           "state":{"queued":{}},"tries":0},
          {"job":{"feedGuid":"feed-b","trackGuid":"running","audioURL":"https://example.org/running.aac"},
           "state":{"running":{}},"tries":1},
          {"job":{"feedGuid":"feed-c","trackGuid":"failed","audioURL":"https://example.org/failed.mp3"},
           "state":{"failed":{}},"tries":3}
        ]}
        """#
        let pendingJSON = #"["running","queued"]"#
        try withFolder { folder, store in
            let downloads = folder.appendingPathComponent("Downloads")
            try FileManager.default.createDirectory(at: downloads, withIntermediateDirectories: true)
            try Data(queueJSON.utf8).write(to: downloads.appendingPathComponent("queue.json"))
            try Data(pendingJSON.utf8).write(to: downloads.appendingPathComponent("pending-deletions.json"))
            let queue = store.readQueue()
            let pending = store.readPendingDeletions()
            try store.writeQueue(queue)
            try store.writePendingDeletions(pending)
            let before = addingStoredCandidates(try JSONSerialization.jsonObject(with: Data(queueJSON.utf8))) as? NSDictionary
            let after = try JSONSerialization.jsonObject(with: XCTUnwrap(store.readQueueBytes())) as? NSDictionary
            XCTAssertNotNil(before)
            XCTAssertEqual(after, before)
            let storedPending = try JSONSerialization.jsonObject(with: XCTUnwrap(store.readPendingDeletionsBytes()))
            XCTAssertEqual(Set(try XCTUnwrap(storedPending as? [String])), ["running", "queued"])
        }
    }

    func testDownloadSettingsDefaultsAndMigration() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = DownloadSettingsStore(defaults: defaults)
        XCTAssertEqual(store.settings.music, .init(autoDownload: false, wifiOnly: true))
        XCTAssertEqual(store.settings.podcasts, .init(autoDownload: false, wifiOnly: true))

        defaults.set(true, forKey: downloadWhatYouAddKey())
        XCTAssertEqual(store.settings.music, .init(autoDownload: true, wifiOnly: true))
        XCTAssertEqual(store.settings.podcasts, .init(autoDownload: false, wifiOnly: true))

        let settings = DownloadSettings(music: .init(autoDownload: false, wifiOnly: false),
                                        podcasts: .init(autoDownload: true, wifiOnly: false))
        store.settings = settings
        XCTAssertEqual(DownloadSettingsStore(defaults: defaults).settings, settings)
        XCTAssertFalse(defaults.bool(forKey: downloadWhatYouAddKey()))
    }

    func testUndoRestoresAFileAndTheRunningAndFailedJobsOfARelease() throws {
        let queue = #"""
        {"entries":[
          {"job":{"feedGuid":"release","trackGuid":"running","audioURL":"https://example.org/running.mp3"},
           "state":{"queued":{}},"tries":1},
          {"job":{"feedGuid":"release","trackGuid":"failed","audioURL":"https://example.org/failed.mp3"},
           "state":{"failed":{}},"tries":3}
        ]}
        """#
        let tracks = ["file", "running", "failed", "no-download"].map { guid in
            LibraryTrack(group: .music, feedGuid: "release", trackGuid: guid, title: guid, artist: "Artist",
                         releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/\(guid).mp3")!)
        }
        let release = LibraryRelease(group: .music, feedGuid: "release", title: "Release", artist: "Artist",
                                     typeWord: "Album", tracks: tracks)
        let downloads = MusicIndexFFI.DownloadModel()
        _ = downloads.update(event: .launch(queue: Data(queue.utf8), pendingDeletions: nil,
                                            downloaded: ["file", "outside-release"], podcastGuids: []))
        _ = downloads.update(event: .network(network: .notMetered, nowMs: 0))
        _ = downloads.update(event: .recovered(tasks: [], nowMs: 0))
        XCTAssertEqual(downloads.update(event: .taskStarted(trackGuid: "running", taskId: "task")),
                       [.resumeTask(taskId: "task")])
        func states() -> [LibraryItemState] {
            release.tracks.map { downloads.trackState(trackGuid: $0.trackGuid, inLibrary: true) }
        }
        let original: [LibraryItemState] = [.downloaded, .downloading(fraction: 0), .failed, .inLibrary]
        XCTAssertEqual(states(), original)

        let guids = downloads.downloadsToRemove(trackGuids: release.tracks.map(\.trackGuid))
        XCTAssertEqual(guids, ["file", "running", "failed"])
        let effects = downloads.update(event: .markForDeletion(trackGuids: guids.sorted(), nowMs: 1))
        XCTAssertTrue(effects.contains(.cancelTask(taskId: "task")))
        XCTAssertEqual(states(), Array(repeating: .inLibrary, count: tracks.count))
        XCTAssertTrue(downloads.playsFromFile(trackGuid: "file"))
        XCTAssertTrue(downloads.hasDownload(trackGuid: "outside-release"))

        var pills = UndoPills()
        _ = pills.removed(Removal(item: .allDownloads, title: release.title, count: UInt32(guids.count)),
                          undo: .download(trackGuids: guids), time: .usual, nowMs: 1)
        let number = try XCTUnwrap(pills.view.pill?.undo)
        let undo = pills.undo(number: number, nowMs: 2)
        guard case .putBack(.download(let restored)) = undo.first else {
            return XCTFail("The undo must restore the downloads.")
        }
        XCTAssertEqual(restored, guids)
        let restoreEffects = downloads.update(event: .keep(trackGuids: restored.sorted(), nowMs: 2))
        XCTAssertTrue(restoreEffects.contains {
            if case .startDownload(let job, _) = $0 { return job.trackGuid == "running" }
            return false
        })
        XCTAssertEqual(states(), original)
    }

    func testWriteThrowsWhenFolderIsAFile() throws {
        try withFolder { folder, _ in
            let file = try temporary(folder)
            let store = DownloadStore(folder: file)
            XCTAssertThrowsError(try store.writeQueue(DownloadQueue()))
            XCTAssertThrowsError(try store.writePendingDeletions(["t"]))
        }
    }
}
