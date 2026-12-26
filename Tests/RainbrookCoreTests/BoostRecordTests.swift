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
    private let plainSender = BoostSender(message: nil, senderName: nil, appName: "Rainbrook", appVersion: nil)

    /// A fixed boost UUID. The record has it in lowercase.
    private let fixedUUID = UUID(uuidString: "6F1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D")!

    /// A manual boost with the fixed UUID and no station name.
    private var context: BoostContext {
        BoostContext(action: .boost, uuid: fixedUUID.uuidString, show: nil, songFeedTitle: nil, feed: nil, positionSeconds: nil)
    }

    func testSenderReadsTheSettings() throws {
        let suite = "BoostRecordTests.sender"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = BoostSettings(defaults: defaults)

        XCTAssertEqual(
            settings.sender(appVersion: nil),
            BoostSender(message: nil, senderName: nil, appName: "Rainbrook", appVersion: nil)
        )

        settings.message = "Great set"
        settings.senderName = "Maik"

        let sender = settings.sender(appVersion: nil)
        XCTAssertEqual(sender.message, "Great set")
        XCTAssertEqual(sender.senderName, "Maik")
        // musicindex ADR 0145 R-ABOUT-5 item 4: each boost sends the fixed app name.
        XCTAssertEqual(sender.appName, "Rainbrook")

        settings.message = "  \n"
        settings.senderName = "\t"
        XCTAssertEqual(settings.sender(appVersion: nil), BoostSender(message: nil, senderName: nil, appName: "Rainbrook", appVersion: nil))
        let manual = BoostSettings.sender(message: "Manual message", senderName: settings.senderName, appVersion: nil)
        XCTAssertEqual(manual.message, "Manual message")
        XCTAssertNil(manual.senderName)
        XCTAssertEqual(manual.appName, "Rainbrook")
        XCTAssertNil(BoostSettings.sender(message: " \n", senderName: "", appVersion: nil).message)

        // musicindex ADR 0145 R-ABOUT-5 items 9 to 11: the name of one boost does not change the stored name.
        settings.senderName = "Maik"
        XCTAssertEqual(BoostSettings.sender(message: "", senderName: settings.senderName, appVersion: nil).senderName, "Maik")
        XCTAssertEqual(BoostSettings.sender(message: "", senderName: "Other", appVersion: nil).senderName, "Other")
        XCTAssertNil(BoostSettings.sender(message: "", senderName: " ", appVersion: nil).senderName)
        XCTAssertEqual(BoostSettings.sender(message: "", senderName: String(repeating: "a", count: 70), appVersion: nil).senderName?.count, 64)
        XCTAssertEqual(settings.sender(appVersion: nil).senderName, "Maik")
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

    /// musicindex ADR 0145 R-ABOUT-5 item 4: the record of a boost has `app_name` "Rainbrook", also when an earlier
    /// version stored another app name.
    func testRecordHasTheFixedAppName() throws {
        let suite = "BoostRecordTests.appName"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("MyApp", forKey: BoostSettings.removedAppNameKey)
        let destination = RelayValueDestination(
            kind: .node(pubkey: String(repeating: "c", count: 66)), name: nil,
            split: 1, fee: false, customKey: nil, customValue: nil
        )
        let json = boostRecordJson(
            part: BoostPart(destination: destination, msat: 1_000), payload: payload(shortPayloadJSON),
            totalSats: 1, sender: BoostSettings(defaults: defaults).sender(appVersion: nil), context: context
        )
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])

        XCTAssertEqual(object["app_name"] as? String, "Rainbrook")
    }
}
