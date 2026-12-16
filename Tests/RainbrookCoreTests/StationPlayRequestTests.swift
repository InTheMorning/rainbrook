import XCTest
import MusicIndexFFI
@testable import RainbrookCore

/// ADR 0053, energy audit item D1: the end of a station play wait sends `StationEvent.close`.
final class StationPlayRequestTests: XCTestCase {
    func testCancelPlaySendsClose() {
        var request = StationPlayRequest()
        request.start(id: "station-a", revision: 4)
        XCTAssertEqual(request.cancel(), .close)
        XCTAssertNil(request.id)
    }

    func testCancelWithNoWaitSendsNothing() {
        var request = StationPlayRequest()
        XCTAssertNil(request.cancel())
        request.start(id: "station-a", revision: 1)
        request.finish()
        XCTAssertNil(request.cancel())
    }

    func testLeavingTheListClosesOnlyWithNoWait() {
        var request = StationPlayRequest()
        XCTAssertEqual(request.leaveList(), .close)
        request.start(id: "station-a", revision: 1)
        XCTAssertNil(request.leaveList())
    }
}
