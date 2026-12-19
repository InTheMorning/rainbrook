import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0150 R-LIVEORDER-1 item 4: the app gives each connection result of a client to the rotation. The
/// crate cases in relay-client/cases/live-item-cases.json examine the rotation itself.
final class LiveValueConnectionTests: XCTestCase {
    func testLiveIsAConnectionAndAWaitIsAFailure() {
        XCTAssertEqual(LiveValueConnection.input(for: .live), .connected)
        XCTAssertEqual(LiveValueConnection.input(for: .waiting(seconds: 2)), .connectionFailed)
        XCTAssertNil(LiveValueConnection.input(for: .connecting))
        XCTAssertNil(LiveValueConnection.input(for: .stopped(value: .notFound)))
    }

    /// Three waits of the client change to the next value, and a live connection sets the count to zero.
    func testThreeWaitsInARowChangeTheValue() {
        let rotation = LiveValueRotation(valueCount: 2)
        let wait = LiveValueConnection.input(for: .waiting(seconds: 1))!
        XCTAssertFalse(rotation.step(input: wait).changed)
        XCTAssertFalse(rotation.step(input: wait).changed)
        XCTAssertFalse(rotation.step(input: LiveValueConnection.input(for: .live)!).changed)
        XCTAssertFalse(rotation.step(input: wait).changed)
        XCTAssertFalse(rotation.step(input: wait).changed)
        let change = rotation.step(input: wait)
        XCTAssertTrue(change.changed)
        XCTAssertEqual(change.current, 1)
    }

    /// Rainbrook ADR 0032 item 6: the backoff between two reads of a document.
    func testBackoffBetweenTwoReads() {
        XCTAssertEqual(LiveValueConnection.backoff(afterFailures: 0), .zero)
        XCTAssertEqual(LiveValueConnection.backoff(afterFailures: 1), .seconds(1))
        XCTAssertEqual(LiveValueConnection.backoff(afterFailures: 3), .seconds(4))
        XCTAssertEqual(LiveValueConnection.backoff(afterFailures: 6), .seconds(30))
        XCTAssertEqual(LiveValueConnection.backoff(afterFailures: 40), .seconds(30))
    }

    /// musicindex ADR 0150 R-LIVEORDER-1 item 5: no wait until each value ended once, then the backoff.
    func testWaitAfterAValueEnded() {
        let three = (1...4).map { LiveValueConnection.endWait(ends: $0, valueCount: 3) }
        XCTAssertEqual(three, [.zero, .zero, .seconds(1), .seconds(2)])
        let one = (1...3).map { LiveValueConnection.endWait(ends: $0, valueCount: 1) }
        XCTAssertEqual(one, [.seconds(1), .seconds(2), .seconds(4)])
    }

    /// musicindex ADR 0150 R-LIVEORDER-2 item 2: a Socket.IO server with no path has the form `Server` and no display
    /// route, so the app uses the Socket.IO client for it.
    func testServerAddressHasNoDisplayRoute() throws {
        let event = try parseRelayEvent(uri: "https://vts.lightningthrashes.com")
        XCTAssertEqual(event.form, .server)
        XCTAssertEqual(event.displayUrl, "")
        let plans = planLiveValues(values: [LiveValueTag(uri: "https://vts.lightningthrashes.com", protocol: "socket.io")])
        guard case .event(let value)? = plans.first else { return XCTFail("expected one event plan") }
        XCTAssertEqual(value.source, .socketIo)
    }
}
