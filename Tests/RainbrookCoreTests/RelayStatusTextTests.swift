import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class RelayStatusTextTests: XCTestCase {
    func testNotFoundShowsTheAddressMessage() {
        XCTAssertEqual(
            RelayStatusText.message(for: .stopped(value: .notFound)),
            "The relay does not know this event. Examine the live value address."
        )
    }

    func testNotReservedShowsTheReserveMessage() {
        XCTAssertEqual(
            RelayStatusText.message(for: .stopped(value: .notReserved)),
            "The relay event is not reserved. Ask the stream producer to reserve it."
        )
    }

    func testWaitingShowsTheRetryMessage() {
        for seconds in [UInt32(1), 2, 4, 8, 16, 30] {
            XCTAssertEqual(
                RelayStatusText.message(for: .waiting(seconds: seconds)),
                "The relay is not available. Rainbrook tries again."
            )
        }
    }

    func testOtherStatusesShowNoMessage() {
        XCTAssertNil(RelayStatusText.message(for: .connecting))
        XCTAssertNil(RelayStatusText.message(for: .live))
        XCTAssertNil(RelayStatusText.message(for: .stopped(value: .requested)))
    }

    func testNoStatusShowsNoMessage() {
        XCTAssertNil(RelayStatusText.message(for: nil))
    }
}
