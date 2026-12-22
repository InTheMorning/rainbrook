import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0047 §The limits: the block record and the daily song record.
final class AutoBoostRecordsTests: XCTestCase {
    private let day = "2026-12-22"

    private func loadedRecords() -> AutoBoostRecords {
        var records = AutoBoostRecords()
        _ = records.load(DailySongRecord())
        return records
    }

    func testABoostWithNoWalletAddsNoRecord() {
        var records = loadedRecords()
        let id = records.start(block: "block", song: "song", day: day)
        records.cancel(id)
        XCTAssertEqual(records.paidBlocks, [], "ADR 0047 §The limits: no wallet, no block record. Call cancel.")
        XCTAssertFalse(records.paidSongs(day: day).contains(identity: "song", day: day))
        XCTAssertNil(records.send(id))
    }

    func testTheKeysAreHeldBeforeTheWalletReadEnds() {
        var records = loadedRecords()
        _ = records.start(block: "block", song: "song", day: day)
        XCTAssertEqual(records.paidBlocks, ["block"])
        XCTAssertTrue(records.paidSongs(day: day).contains(identity: "song", day: day))
    }

    func testASentBoostKeepsItsRecords() throws {
        var records = loadedRecords()
        let id = records.start(block: "block", song: "song", day: day)
        let stored = try XCTUnwrap(records.send(id))
        records.cancel(id)
        XCTAssertTrue(stored.contains(identity: "song", day: day))
        XCTAssertEqual(records.paidBlocks, ["block"])
        XCTAssertTrue(records.paidSongs(day: day).contains(identity: "song", day: day))
    }

    func testCancelKeepsTheRecordOfASecondBoostWithTheSameSong() {
        var records = loadedRecords()
        let first = records.start(block: "one", song: "song", day: day)
        let second = records.start(block: "two", song: "song", day: day)
        _ = records.send(second)
        records.cancel(first)
        XCTAssertEqual(records.paidBlocks, ["two"])
        XCTAssertTrue(records.paidSongs(day: day).contains(identity: "song", day: day))
    }

    func testASongSentBeforeTheLoadGoesIntoTheStoredRecord() {
        var records = AutoBoostRecords()
        XCTAssertNil(records.send(records.start(block: "block", song: "new", day: day)))
        let stored = DailySongRecord()
        stored.insert(identity: "old", day: day)
        let merged = records.load(stored)
        XCTAssertTrue(merged.contains(identity: "old", day: day))
        XCTAssertTrue(merged.contains(identity: "new", day: day))
    }

    func testALateSendOfAnEarlierDayKeepsTheSongsOfTheNewDay() {
        var records = loadedRecords()
        let late = records.start(block: "one", song: "late", day: "2026-12-21")
        _ = records.send(records.start(block: "two", song: "song", day: day))
        XCTAssertNil(records.send(late))
        XCTAssertTrue(records.paidSongs(day: day).contains(identity: "song", day: day))
    }

    func testALateStartOfAnEarlierDayKeepsTheSongsOfTheNewDay() {
        var records = loadedRecords()
        _ = records.send(records.start(block: "one", song: "song", day: day))
        let waiting = records.start(block: "two", song: "second", day: day)
        XCTAssertNil(records.send(records.start(block: "three", song: "late", day: "2026-12-21")))
        records.cancel(records.start(block: "four", song: "late", day: "2026-12-21"))
        XCTAssertNotNil(records.send(waiting))
        XCTAssertTrue(records.paidSongs(day: day).contains(identity: "song", day: day))
        XCTAssertTrue(records.paidSongs(day: day).contains(identity: "second", day: day))
    }

    func testTheEndOfTheSessionClearsTheBlocksAndKeepsTheSongs() {
        var records = loadedRecords()
        _ = records.send(records.start(block: "one", song: "song", day: day))
        let waiting = records.start(block: "two", song: nil, day: day)
        records.endSession()
        XCTAssertNil(records.send(waiting))
        XCTAssertEqual(records.paidBlocks, [])
        XCTAssertTrue(records.paidSongs(day: day).contains(identity: "song", day: day))
    }
}
