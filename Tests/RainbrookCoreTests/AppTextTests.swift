import XCTest
@testable import RainbrookCore

/// musicindex ADR 0162. A Linux test has no catalog, so each text is the English text of the key.
final class AppTextTests: XCTestCase {
    func testAMissingTextGivesTheEnglishText() {
        XCTAssertEqual(appText("Connected"), "Connected")
        XCTAssertEqual(appText("Show", context: "podcast"), "Show", "ADR 0162 R-LANG-2: the client never shows the key.")
    }

    func testTheValuesGoIntoTheText() {
        XCTAssertEqual(appText("Connected to %@.", "Alby 50%"), "Connected to Alby 50%.")
        XCTAssertEqual(appText("%lld methods available.", count: 3), "3 methods available.")
        XCTAssertEqual(appText("%lld of %2$@", count: 3, "x"), "3 of x")
    }

    func testATextWithNoValueIsNotAFormat() {
        XCTAssertEqual(appText("100% of a boost"), "100% of a boost")
    }

    /// ADR 0162 R-LANG-5 item 5.
    func testTheLocaleUsesTheLanguageOfTheLabels() {
        let french = Locale(identifier: "fr_CA")
        XCTAssertEqual(textLocale(language: "fr", system: french), french)
        XCTAssertEqual(textLocale(language: "en", system: french).identifier, "en")
        let quebec = textLocale(language: "fr-CA", system: Locale(identifier: "en_US"))
        XCTAssertEqual(quebec.region?.identifier, "CA", "ADR 0162 R-LANG-3 item 6: the locale keeps the region.")
        XCTAssertEqual(textLocale(language: "en", system: Locale(identifier: "en_GB")).identifier, "en_GB")
    }
}
