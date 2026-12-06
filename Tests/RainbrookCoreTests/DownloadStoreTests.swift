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
            let job = DownloadJob(feedGuid: "f", trackGuid: guid, audioURL: URL(string: "https://example.org/audio.aac")!)
            let source = try temporary(folder)
            let file = try store.store(source, job: job)
            XCTAssertFalse(FileManager.default.fileExists(atPath: source.path))
            XCTAssertEqual(file.deletingLastPathComponent().standardizedFileURL,
                           folder.appendingPathComponent("Downloads").standardizedFileURL)
            XCTAssertEqual(file.pathExtension, "aac")
            XCTAssertEqual(try Data(contentsOf: file), Data("audio".utf8))
            XCTAssertEqual(store.file(trackGuid: guid), file)
            XCTAssertEqual(store.downloadedTrackGuids(), [guid])
            #if !os(Linux)
            XCTAssertEqual(try file.deletingLastPathComponent().resourceValues(
                forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)
            #endif
            let replacement = DownloadJob(feedGuid: "f", trackGuid: guid, audioURL: URL(string: "https://example.org/audio")!)
            let replaced = try store.store(temporary(folder), job: replacement)
            XCTAssertEqual(replaced.pathExtension, "mp3")
            XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
            XCTAssertEqual(store.file(trackGuid: guid), replaced)
            _ = try store.store(temporary(folder), job: replacement)
            store.delete(trackGuids: [guid, "unknown"])
            XCTAssertNil(store.file(trackGuid: guid))
            XCTAssertTrue(store.downloadedTrackGuids().isEmpty)
        }
    }

    func testQueueAndPendingDeletionsPersistenceAndInvalidFiles() throws {
        try withFolder { folder, store in
            XCTAssertTrue(store.readPendingDeletions().isEmpty)
            XCTAssertEqual(store.readQueue(), DownloadQueue())
            var queue = DownloadQueue()
            queue.enqueue([DownloadJob(feedGuid: "f", trackGuid: "t", audioURL: URL(string: "https://example.org/a")!)])
            _ = queue.start(now: 0)
            try store.writeQueue(queue)
            try store.writePendingDeletions(["t", "other"])
            XCTAssertEqual(store.readQueue(), queue)
            XCTAssertEqual(store.readPendingDeletions(), ["t", "other"])
            XCTAssertTrue(store.downloadedTrackGuids().isEmpty)
            for name in ["queue.json", "pending-deletions.json"] {
                try Data("bad JSON".utf8).write(to: folder.appendingPathComponent("Downloads/\(name)"))
            }
            XCTAssertEqual(store.readQueue(), DownloadQueue())
            XCTAssertTrue(store.readPendingDeletions().isEmpty)
        }
    }

    func testPlaybackSourceAndLibraryJob() throws {
        try withFolder { folder, store in
            let track = LibraryTrack(feedGuid: "f", trackGuid: "t", title: "T", artist: "A",
                                     releaseTitle: "R", typeWord: "Album", audioURL: URL(string: "https://example.org/a.mp3")!)
            let job = DownloadJob(track: track)
            XCTAssertEqual(job.feedGuid, track.feedGuid)
            XCTAssertEqual(job.id, track.trackGuid)
            XCTAssertEqual(job.audioURL, track.audioURL)
            XCTAssertEqual(PlaybackSource.url(for: track.queueItem, store: store), track.audioURL)
            let file = try store.store(temporary(folder), job: job)
            XCTAssertEqual(PlaybackSource.url(for: track.queueItem, store: store), file)
            let other = QueueItem(feedGuid: "f", trackGuid: "other", title: "Other", audioURL: track.audioURL)
            XCTAssertEqual(PlaybackSource.url(for: other, store: store), other.audioURL)
        }
    }

    func testSettingDefaultsOffAndPersists() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let setting = DownloadWhatYouAddSetting(defaults: defaults)
        XCTAssertFalse(setting.isEnabled)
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
