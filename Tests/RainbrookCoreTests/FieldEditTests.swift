import Foundation
import XCTest
@testable import RainbrookCore

final class FieldEditTests: XCTestCase {
    func testBoostAmountUsesTheStoredAmountInErrors() {
        XCTAssertEqual(SettingsEdit.boostAmount("250", stored: 100), .valid(250))
        for text in ["0", "100001", "abc", "", "1.5"] {
            XCTAssertEqual(SettingsEdit.boostAmount(text, stored: 100),
                           .invalid("Enter 1 to 100,000 sats. The amount stays 100 sats."))
        }
        XCTAssertEqual(SettingsEdit.boostAmount("bad", stored: 1000),
                       .invalid("Enter 1 to 100,000 sats. The amount stays 1,000 sats."))
    }

    func testMinimumPlayTime() {
        for value in [0, 60, 600] {
            XCTAssertEqual(SettingsEdit.minimumPlaySeconds(String(value), stored: 60), .valid(value))
        }
        for text in ["-1", "601", "abc"] {
            XCTAssertEqual(SettingsEdit.minimumPlaySeconds(text, stored: 60),
                           .invalid("Enter 0 to 600 seconds. The time stays 60 seconds."))
        }
    }

    func testCustomDailyLimit() {
        for value in [1, 250, 1_000_000] {
            XCTAssertEqual(SettingsEdit.customDailyLimit(String(value), stored: 1000), .valid(value))
        }
        for text in ["0", "1000001", "abc", "1.5"] {
            XCTAssertEqual(SettingsEdit.customDailyLimit(text, stored: 1000),
                           .invalid("Enter 1 to 1,000,000 sats. The limit stays 1,000 sats."))
        }
    }

    func testMessageLength() {
        let text = String(repeating: "é", count: 200)
        XCTAssertEqual(SettingsEdit.boostMessage(text), .valid(text))
        XCTAssertEqual(SettingsEdit.boostMessage(text + "a"), .invalid("Use a maximum of 200 characters."))
        XCTAssertEqual(SettingsEdit.boostMessage(""), .valid(""))
    }

    func testNamesKeepTheTypedText() {
        for edit in [SettingsEdit.senderName, SettingsEdit.appName] {
            let text = String(repeating: "a", count: 64)
            XCTAssertEqual(edit(text), .valid(text))
            XCTAssertEqual(edit(text + "a"), .invalid("Use a maximum of 64 characters."))
            XCTAssertEqual(edit(""), .valid(""))
            XCTAssertEqual(edit("  My app  "), .valid("  My app  "))
        }
    }

    func testStoredAppNameKeepsTextAndSenderUsesTheDefaultForEmptyText() throws {
        let suite = "FieldEditTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = BoostSettings(defaults: defaults)
        settings.appName = "  My app  "
        XCTAssertEqual(settings.storedAppName, "  My app  ")
        XCTAssertEqual(settings.appName, "My app")
        settings.appName = ""
        XCTAssertEqual(settings.storedAppName, "")
        XCTAssertEqual(settings.appName, "Rainbrook")
    }
}
