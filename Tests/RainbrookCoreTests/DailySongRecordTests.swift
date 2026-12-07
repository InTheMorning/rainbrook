import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class DailySongRecordTests: XCTestCase {
    func testNewDayRemovesEarlierIdentities() {
        var record = DailySongRecord()
        record.insert("feed-a item-a", on: "2026-12-02")
        record.insert("feed-b item-b", on: "2026-12-03")
        XCTAssertFalse(record.contains("feed-a item-a", on: "2026-12-02"))
        XCTAssertTrue(record.contains("feed-b item-b", on: "2026-12-03"))
        XCTAssertEqual(record.day, "2026-12-03")
    }

    func testSongIdentityNeedsItemGuid() throws {
        let payload = try XCTUnwrap(decodeLiveValue(body: Data("""
        {"title":"Track","eventGuid":"event","blockGuid":"block","feedGuid":"feed"}
        """.utf8)))
        XCTAssertNil(DailySongRecord.songIdentity(of: payload))
    }

    func testFileStoreLoadsSavedRecordAndReturnsEmptyForMissingOrBadFile() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("daily-song-record.json")
        let missingStore = DailySongRecordFileStore(fileURL: file)
        let missing = await missingStore.load()
        XCTAssertEqual(missing, DailySongRecord())

        var record = DailySongRecord()
        record.insert("feed item", on: "2026-12-03")
        await missingStore.save(record)
        let loaded = await DailySongRecordFileStore(fileURL: file).load()
        XCTAssertEqual(loaded, record)

        try Data("not json".utf8).write(to: file)
        let badFile = await DailySongRecordFileStore(fileURL: file).load()
        XCTAssertEqual(badFile, DailySongRecord())
    }
}
