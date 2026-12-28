import XCTest
import MusicIndexFFI
@testable import RainbrookCore

/// ADR 0053, energy audit item D1: the app sends `StationEvent.close` when no list shows and no play waits.
final class StationPlayRequestTests: XCTestCase {
    func testCancelWithNoListSendsClose() {
        var request = StationPlayRequest()
        request.start(id: "station-a", revision: 4)
        XCTAssertEqual(request.cancel(), .close)
        XCTAssertNil(request.id)
        XCTAssertNil(request.cancel())
    }

    func testResultWithNoListSendsNothing() {
        var request = StationPlayRequest()
        XCTAssertNil(request.finish())
        request.start(id: "station-a", revision: 1)
        XCTAssertNil(request.finish())
        XCTAssertNil(request.cancel())
    }

    func testCancelKeepsTheReadsOfAListThatShows() {
        var request = StationPlayRequest()
        request.openList()
        request.start(id: "station-a", revision: 1)
        XCTAssertNil(request.cancel())
        XCTAssertNil(request.id)
        XCTAssertEqual(request.leaveList(), .close)
    }

    func testLeavingTheListClosesItOneTime() {
        var request = StationPlayRequest()
        XCTAssertNil(request.leaveList())
        request.openList()
        XCTAssertEqual(request.leaveList(), .close)
        XCTAssertNil(request.leaveList())
    }

    func testLeavingDuringAWaitClosesAtTheEndOfTheWait() {
        for end in [{ $0.finish() }, { $0.cancel() }] as [(inout StationPlayRequest) -> StationEvent?] {
            var request = StationPlayRequest()
            request.openList()
            request.start(id: "station-a", revision: 1)
            XCTAssertNil(request.leaveList())
            XCTAssertNil(request.leaveList())
            XCTAssertEqual(end(&request), .close)
            XCTAssertNil(end(&request))
        }
    }

    func testAListThatShowsAgainDuringAWaitStaysOpen() {
        var request = StationPlayRequest()
        request.openList()
        request.start(id: "station-a", revision: 1)
        XCTAssertNil(request.leaveList())
        request.openList()
        XCTAssertNil(request.finish())
        XCTAssertEqual(request.leaveList(), .close)
    }

    func testANewListNeedsNoClose() {
        var request = StationPlayRequest()
        request.openList()
        request.start(id: "station-a", revision: 1)
        XCTAssertNil(request.leaveList())
        request.replaceList()
        XCTAssertNil(request.id)
        XCTAssertNil(request.finish())
    }
}
