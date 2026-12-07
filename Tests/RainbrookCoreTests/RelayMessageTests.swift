import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class RelayMessageTests: XCTestCase {

    // MARK: - NostrFilter and ClientMessage

    func testRequestEncodesEventReferencesUnderTheHashEKey() {
        let filter = NostrFilter(authors: ["abc"], eventReferences: ["deadbeef"])
        let text = ClientMessage.request(subscriptionID: "sub1", filter: filter)
        XCTAssertTrue(text.contains("\"#e\":[\"deadbeef\"]"))
        XCTAssertTrue(text.hasPrefix("[\"REQ\",\"sub1\","))
        XCTAssertTrue(text.hasSuffix("]"))
    }

    func testRequestOmitsFilterFieldsThatAreNil() {
        let filter = NostrFilter(authors: ["abc"])
        let text = ClientMessage.request(subscriptionID: "sub1", filter: filter)
        XCTAssertFalse(text.contains("kinds"))
        XCTAssertFalse(text.contains("#e"))
        XCTAssertFalse(text.contains("limit"))
        XCTAssertTrue(text.contains("\"authors\":[\"abc\"]"))
    }

    func testCloseEncodesTheSubscriptionID() {
        XCTAssertEqual(ClientMessage.close(subscriptionID: "sub1"), "[\"CLOSE\",\"sub1\"]")
    }

    func testEventWrapsTheEventJSON() {
        XCTAssertEqual(ClientMessage.event(json: "{\"kind\":1}"), "[\"EVENT\",{\"kind\":1}]")
    }

    // MARK: - RelayMessage decoding

    /// The client sends the event text of the message to musicindex-lib. The text must keep a valid signature.
    func testDecodesEventAndTheEventTextKeepsItsSignature() throws {
        let infoCase = try NWCCases.load().walletInfo("nip44_v2 listed")
        let text = "[\"EVENT\",\"sub1\",\(infoCase.event)]"
        guard case .event(let subscriptionID, let eventJSON) = try RelayMessage(text: text) else {
            return XCTFail("Expected an event message.")
        }
        XCTAssertEqual(subscriptionID, "sub1")
        XCTAssertEqual(try nwcWalletInfo(uri: infoCase.uri, eventJson: eventJSON).cipher, .nip44V2)
    }

    func testEventThatIsNotAnObjectIsMalformed() {
        XCTAssertThrowsError(try RelayMessage(text: "[\"EVENT\",\"sub1\",[1]]")) { error in
            XCTAssertEqual(error as? RelayMessage.Error, .malformed)
        }
    }

    func testDecodesOK() throws {
        let message = try RelayMessage(text: "[\"OK\",\"eventid1\",true,\"accepted\"]")
        XCTAssertEqual(message, .ok(eventID: "eventid1", accepted: true, message: "accepted"))
    }

    func testDecodesEndOfStoredEvents() throws {
        let message = try RelayMessage(text: "[\"EOSE\",\"sub1\"]")
        XCTAssertEqual(message, .endOfStoredEvents(subscriptionID: "sub1"))
    }

    func testDecodesNotice() throws {
        let message = try RelayMessage(text: "[\"NOTICE\",\"rate limited\"]")
        XCTAssertEqual(message, .notice("rate limited"))
    }

    func testDecodesClosed() throws {
        let message = try RelayMessage(text: "[\"CLOSED\",\"sub1\",\"shutting down\"]")
        XCTAssertEqual(message, .closed(subscriptionID: "sub1", message: "shutting down"))
    }

    // MARK: - RelayMessage decoding failures

    func testThrowsForTextThatIsNotJSON() {
        XCTAssertThrowsError(try RelayMessage(text: "not json")) { error in
            XCTAssertEqual(error as? RelayMessage.Error, .malformed)
        }
    }

    func testThrowsForAnEmptyArray() {
        XCTAssertThrowsError(try RelayMessage(text: "[]")) { error in
            XCTAssertEqual(error as? RelayMessage.Error, .malformed)
        }
    }

    func testThrowsForAKnownTypeWithTheWrongShape() {
        XCTAssertThrowsError(try RelayMessage(text: "[\"EVENT\",\"sub1\"]")) { error in
            XCTAssertEqual(error as? RelayMessage.Error, .malformed)
        }
    }

    func testThrowsForAnUnknownType() {
        XCTAssertThrowsError(try RelayMessage(text: "[\"AUTH\",\"challenge\"]")) { error in
            XCTAssertEqual(error as? RelayMessage.Error, .unknownType("AUTH"))
        }
    }
}
