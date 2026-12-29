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

    /// ADR 0162: the saved queue keeps a name, and the title of a release or of a playlist does not change.
    func testTheSavedQueueKeepsANameAndNotAText() {
        XCTAssertEqual(QueueContextTitle.allCases.map { QueueContextTitle.shown($0.rawValue) },
                       ["Tracks", "Episodes", "In your Library"])
        XCTAssertEqual(QueueContextTitle.shown("Tracks"), "Tracks")
        XCTAssertEqual(QueueContextTitle.shown("My mix"), "My mix")
        XCTAssertNil(QueueContextTitle.shown(nil))
        // musicindex ADR 0171 R-QUEUELOOK-2 items 2 and 3.
        XCTAssertEqual(QueueContextTitle.header("100% %@"), "Next from: 100% %@")
        XCTAssertEqual(QueueContextTitle.header("rainbrook:tracks"), "Next from: Tracks")
        XCTAssertEqual(QueueContextTitle.header(nil), "Next")
    }

    /// ADR 0162 R-LANG-4: musicindex-lib gives the plural and the group sign.
    func testACountComesFromTheSharedText() {
        XCTAssertEqual(ActionMessageText.count(1, unit: .release), "1 release")
        XCTAssertEqual(ActionMessageText.count(5000, unit: .track), "5,000 tracks")
    }

    func testTheUnitOfAFieldHasNoNumber() {
        XCTAssertEqual(unitWord(appText("%lld|sats", count: 21)), "sats")
        XCTAssertEqual(unitWord("sat"), "sat")
    }

    func testALineBreakStartsTheSecondLineOfAMenuItem() {
        XCTAssertEqual(menuLines("Du même artiste\nIndochine").title, "Du même artiste")
        XCTAssertEqual(menuLines("Du même artiste\nIndochine").detail, "Indochine")
        XCTAssertEqual(menuLines("More from Indochine").title, "More from Indochine")
        XCTAssertNil(menuLines("More from Indochine").detail)
    }
}
