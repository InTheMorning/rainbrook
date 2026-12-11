import Foundation
import XCTest
@testable import RainbrookCore

final class StationListTests: XCTestCase {
    private func station(_ name: String) throws -> Station {
        try Station(name: name, streamText: "https://example.org/stream", alternateStreamText: "", trackInfoText: "")
    }

    func testRowsWithoutDeletionKeepStationOrder() throws {
        let stations = try [station("First"), station("Second"), station("Third")]
        XCTAssertEqual(StationList.rows(stations: stations), stations.map { .station($0) })
        XCTAssertEqual(StationList.rows(stations: []), [])
    }

}
