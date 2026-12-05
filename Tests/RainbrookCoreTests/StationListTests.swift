import Foundation
import XCTest
@testable import RainbrookCore

final class StationListTests: XCTestCase {
    private func station(_ name: String) throws -> Station {
        try Station(name: name, streamText: "https://example.org/stream", alternateStreamText: "", trackInfoText: "")
    }

    func testRowsWithoutDeletionKeepStationOrder() throws {
        let stations = try [station("First"), station("Second"), station("Third")]
        XCTAssertEqual(StationList.rows(stations: stations, pending: nil), stations.map { .station($0) })
        XCTAssertEqual(StationList.rows(stations: [], pending: nil), [])
    }

    func testDeletionKeepsItsPreviousPositionAndIdentity() throws {
        let stations = try [station("First"), station("Third"), station("Fourth")]
        let deleted = try station("Night Drive")
        let deletion = StationDeletion(station: deleted, index: 1, wasSelected: true)
        let rows = StationList.rows(stations: stations, pending: deletion)
        XCTAssertEqual(rows, [.station(stations[0]), .deleted(deletion), .station(stations[1]), .station(stations[2])])
        XCTAssertEqual(rows[1].id, deleted.id)
        XCTAssertEqual(deletion.message, "Deleted \"Night Drive\".")
    }

    func testDeletionAfterEndGivesLastRow() throws {
        let kept = try station("First")
        let deletion = StationDeletion(station: try station("Deleted"), index: 10, wasSelected: false)
        XCTAssertEqual(StationList.rows(stations: [kept], pending: deletion), [.station(kept), .deleted(deletion)])
        XCTAssertEqual(StationList.rows(stations: [], pending: deletion), [.deleted(deletion)])
    }

    func testNewDeletionReplacesPreviousMessage() throws {
        let first = StationDeletion(station: try station("First"), index: 0, wasSelected: false)
        let second = StationDeletion(station: try station("Second"), index: 1, wasSelected: false)
        XCTAssertEqual(StationList.rows(stations: [], pending: first), [.deleted(first)])
        XCTAssertEqual(StationList.rows(stations: [], pending: second), [.deleted(second)])
    }
}
