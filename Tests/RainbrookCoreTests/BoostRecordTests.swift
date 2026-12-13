import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class BoostRecordTests: XCTestCase {
    private let shortPayloadJSON = """
    { "title": "T", "eventGuid": "e", "blockGuid": "b", "value": { "destinations": [] } }
    """

    private func payload(_ json: String) -> RelayValuePayload {
        try! decodeLiveValue(body: Data(json.utf8))!
    }

    /// A sender with no message and no sender name.
    private let plainSender = BoostSender(message: nil, senderName: nil, appName: "Rainbrook")

    /// A fixed boost UUID. The record has it in lowercase.
    private let fixedUUID = UUID(uuidString: "6F1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D")!

    /// A manual boost with the fixed UUID and no station name.
    private var context: BoostContext {
        BoostContext(action: .boost, uuid: fixedUUID.uuidString, stationName: nil)
    }

    func testSenderReadsTheSettings() throws {
        let suite = "BoostRecordTests.sender"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = BoostSettings(defaults: defaults)

        XCTAssertEqual(
            settings.sender,
            BoostSender(message: nil, senderName: nil, appName: "Rainbrook")
        )

        settings.message = "Great set"
        settings.senderName = "Maik"
        settings.appName = "MyApp"

        let sender = settings.sender
        XCTAssertEqual(sender.message, "Great set")
        XCTAssertEqual(sender.senderName, "Maik")
        XCTAssertEqual(sender.appName, "MyApp")

        settings.message = "  \n"
        settings.senderName = "\t"
        settings.appName = " "
        XCTAssertEqual(settings.sender, BoostSender(message: nil, senderName: nil, appName: "Rainbrook"))
        let manual = settings.sender(message: "Manual message")
        XCTAssertEqual(manual.message, "Manual message")
        XCTAssertNil(manual.senderName)
        XCTAssertEqual(manual.appName, "Rainbrook")
        XCTAssertNil(settings.sender(message: " \n").message)
    }

    /// musicindex ADR 0114 R-AMOUNT-5 item 3: `value_msat` is the millisats of the part.
    func testValueMsatIsTheMillisatsOfThePart() throws {
        let destination = RelayValueDestination(
            kind: .node(pubkey: String(repeating: "c", count: 66)), name: nil,
            split: 1, fee: false, customKey: nil, customValue: nil
        )
        let json = boostRecordJson(
            part: BoostPart(destination: destination, msat: 42_750), payload: payload(shortPayloadJSON),
            totalSats: 100, sender: plainSender, context: context
        )
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])

        XCTAssertEqual(object["value_msat"] as? Int, 42_750)
    }

    // The lib record cases at c0f36ff do not check the two rules below. Delete these tests when a lib case checks
    // each rule.

    private func record(payloadJSON: String, sender: BoostSender, stationName: String?) throws -> [String: Any] {
        let destination = RelayValueDestination(
            kind: .node(pubkey: String(repeating: "c", count: 66)), name: nil,
            split: 1, fee: false, customKey: nil, customValue: nil
        )
        let json = boostRecordJson(
            part: BoostPart(destination: destination, msat: 5_000), payload: payload(payloadJSON), totalSats: 100,
            sender: sender, context: BoostContext(action: .boost, uuid: fixedUUID.uuidString, stationName: stationName)
        )
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    func testPodcastIsThePodcastNameOfThePayloadWhenAStationNameIsAlsoSet() throws {
        let payloadJSON = """
        { "title": "T", "eventGuid": "e", "blockGuid": "b", "podcastName": "Jazz Hour",
          "value": { "destinations": [] } }
        """
        let object = try record(payloadJSON: payloadJSON, sender: plainSender, stationName: "Radio One")

        XCTAssertEqual(object["podcast"] as? String, "Jazz Hour")
    }

    func testRecordWithoutMessageAndSenderNameUsesTheSenderAppName() throws {
        let sender = BoostSender(message: nil, senderName: nil, appName: "MyApp")
        let object = try record(payloadJSON: shortPayloadJSON, sender: sender, stationName: nil)

        XCTAssertEqual(object["app_name"] as? String, "MyApp")
        XCTAssertNil(object["message"])
        XCTAssertNil(object["sender_name"])
    }
}
