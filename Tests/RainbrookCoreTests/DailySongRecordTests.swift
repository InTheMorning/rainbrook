import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class DailySongRecordTests: XCTestCase {
    func testFileStoreLoadsSavedRecordAndReturnsEmptyForMissingOrBadFile() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("daily-song-record.json")
        let missingStore = DailySongRecordFileStore(fileURL: file)
        let missing = await missingStore.load()
        XCTAssertNil(missing.day())

        let record = DailySongRecord()
        record.insert(identity: "feed item", day: "2026-12-03")
        await missingStore.save(record)
        let loaded = await DailySongRecordFileStore(fileURL: file).load()
        XCTAssertTrue(loaded.contains(identity: "feed item", day: "2026-12-03"))

        try Data("not json".utf8).write(to: file)
        let badFile = await DailySongRecordFileStore(fileURL: file).load()
        XCTAssertNil(badFile.day())
    }

    /// A file that the Swift `Codable` record wrote before the binding change stays readable.
    func testFileStoreReadsTheOldSwiftJSONForm() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent("daily-song-record.json")
        try Data(#"{"day":"2026-12-03","identities":["feed-a item-a","feed-b item-b"]}"#.utf8).write(to: file)
        let loaded = await DailySongRecordFileStore(fileURL: file).load()
        XCTAssertEqual(loaded.day(), "2026-12-03")
        XCTAssertTrue(loaded.contains(identity: "feed-a item-a", day: "2026-12-03"))
        XCTAssertTrue(loaded.contains(identity: "feed-b item-b", day: "2026-12-03"))
        XCTAssertFalse(loaded.contains(identity: "feed-a item-a", day: "2026-12-04"))
    }
}
