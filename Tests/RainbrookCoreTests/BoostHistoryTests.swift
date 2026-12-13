import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class BoostHistoryTests: XCTestCase {
    private var tempDirectory: URL!

    override func setUp() {
        tempDirectory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(".build/boost-history-tests/" + UUID().uuidString)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDirectory)
    }

    private func entry(sats: Int64) -> BoostHistoryEntry {
        BoostHistoryEntry(
            id: UUID().uuidString, dateSeconds: 1_700_000_000, kind: .auto, title: "Track", artist: "Artist",
            amountSats: sats, message: nil, parts: []
        )
    }

    func testStoreLoadsMissingFileWithoutCreatingIt() async {
        let fileURL = tempDirectory.appendingPathComponent("history.json")
        let loaded = await BoostHistoryFileStore(fileURL: fileURL).load()
        XCTAssertEqual(loaded, [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: fileURL.path))
    }

    func testStoreCreatesFolderAndPersistsAddedEntries() async {
        let fileURL = tempDirectory.appendingPathComponent("history/history.json")
        let store = BoostHistoryFileStore(fileURL: fileURL)
        let first = entry(sats: 50)
        let second = entry(sats: 100)
        _ = await store.add(first)
        let added = await store.add(second)
        let loaded = await BoostHistoryFileStore(fileURL: fileURL).load()
        XCTAssertEqual(added, [second, first])
        XCTAssertEqual(loaded, [second, first])
    }

    func testStorePersistsUpdatedEntryAtItsPosition() async {
        let fileURL = tempDirectory.appendingPathComponent("history.json")
        let store = BoostHistoryFileStore(fileURL: fileURL)
        let first = entry(sats: 50)
        let second = entry(sats: 100)
        _ = await store.add(first)
        _ = await store.add(second)
        var updated = first
        updated.parts = [BoostPartResult(
            name: "A", kind: .keysend, msat: 50_000, result: .confirmed,
            failure: nil, retry: nil, attempts: 2, path: .keysend
        )]
        let result = await store.update(updated)
        let loaded = await BoostHistoryFileStore(fileURL: fileURL).load()
        XCTAssertEqual(result, [second, updated])
        XCTAssertEqual(loaded, [second, updated])
    }

    func testStoreRemovesBadEntryAndRewritesFileDuringLoad() async throws {
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        let fileURL = tempDirectory.appendingPathComponent("history.json")
        let first = entry(sats: 50)
        let second = entry(sats: 100)
        let bytes = try XCTUnwrap(boostWriteHistory(entries: [first, second]))
        var objects = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [Any])
        objects.insert(["id": "invalid"], at: 1)
        try JSONSerialization.data(withJSONObject: objects).write(to: fileURL)
        let loaded = await BoostHistoryFileStore(fileURL: fileURL).load()
        XCTAssertEqual(loaded, [first, second])
        let rewrittenBytes = try Data(contentsOf: fileURL)
        XCTAssertEqual(rewrittenBytes, bytes)
        let reloaded = await BoostHistoryFileStore(fileURL: fileURL).load()
        XCTAssertEqual(reloaded, [first, second])
    }

    func testStoreKeepsBadJSONFileWhenItAddsAnEntry() async throws {
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        let fileURL = tempDirectory.appendingPathComponent("history.json")
        let bytes = Data("not json".utf8)
        try bytes.write(to: fileURL)
        let store = BoostHistoryFileStore(fileURL: fileURL)
        let loaded = await store.load()
        XCTAssertEqual(loaded, [])
        let added = entry(sats: 50)
        _ = await store.add(added)

        let names = try FileManager.default.contentsOfDirectory(atPath: tempDirectory.path)
        let kept = try XCTUnwrap(names.first { $0.hasPrefix("history.json.unreadable-") })
        XCTAssertEqual(try Data(contentsOf: tempDirectory.appendingPathComponent(kept)), bytes)
        let reloaded = await BoostHistoryFileStore(fileURL: fileURL).load()
        XCTAssertEqual(reloaded, [added])
    }

    func testStoreKeepsAnEmptyHistoryFileInPlace() async throws {
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        let fileURL = tempDirectory.appendingPathComponent("history.json")
        try XCTUnwrap(boostWriteHistory(entries: [])).write(to: fileURL)
        let loaded = await BoostHistoryFileStore(fileURL: fileURL).load()
        XCTAssertEqual(loaded, [])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: tempDirectory.path), ["history.json"])
    }

    func testStoreKeepsOldFileWhenLibCannotEncodeEntry() async throws {
        let fileURL = tempDirectory.appendingPathComponent("history.json")
        let store = BoostHistoryFileStore(fileURL: fileURL)
        let original = entry(sats: 50)
        _ = await store.add(original)
        let bytes = try Data(contentsOf: fileURL)
        var invalid = entry(sats: 100)
        invalid.id = "invalid"
        let added = await store.add(invalid)
        XCTAssertEqual(added, [invalid, original])
        XCTAssertEqual(try Data(contentsOf: fileURL), bytes)
        let loaded = await BoostHistoryFileStore(fileURL: fileURL).load()
        XCTAssertEqual(loaded, [original])
    }

    func testStoreReturnsEntryWhenFileWriteFails() async throws {
        try FileManager.default.createDirectory(at: tempDirectory, withIntermediateDirectories: true)
        let fileURL = tempDirectory.appendingPathComponent("folder")
        try FileManager.default.createDirectory(at: fileURL, withIntermediateDirectories: true)
        let original = entry(sats: 50)
        let added = await BoostHistoryFileStore(fileURL: fileURL).add(original)
        XCTAssertEqual(added, [original])
        let contents = try FileManager.default.contentsOfDirectory(atPath: fileURL.path)
        XCTAssertEqual(contents, [])
    }
}
