import Foundation
import XCTest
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

    func testSettingDefaultsOffAndPersists() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let setting = DownloadWhatYouAddSetting(defaults: defaults)
        setting.isEnabled = true
        XCTAssertTrue(DownloadWhatYouAddSetting(defaults: defaults).isEnabled)
        setting.isEnabled = false
        XCTAssertFalse(setting.isEnabled)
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
