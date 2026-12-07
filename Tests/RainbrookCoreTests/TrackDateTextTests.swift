import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0031 rules 6 to 8: the date text of the lines stays in the app, because it uses the locale.
/// The case file `track-lines-cases.json` of musicindex-lib tests the publication day of the lines.
final class TrackDateTextTests: XCTestCase {
    private func lines(date: RelayPublicationDay?) -> TrackLines {
        TrackLines(title: "T", artist: "A", artwork: nil, album: nil, date: date)
    }

    func testTheDateTextOfTheLines() {
        let result = lines(date: RelayPublicationDay(year: 2026, month: 11, day: 12))

        XCTAssertEqual(result.dateText(locale: Locale(identifier: "en_US")), "Nov 12, 2026")
        XCTAssertEqual(
            result.dateAccessibilityLabel(locale: Locale(identifier: "en_US")), "Publication date, Nov 12, 2026"
        )
    }

    func testLinesWithNoDateGiveNoDateText() {
        let result = lines(date: nil)

        XCTAssertNil(result.dateText())
        XCTAssertNil(result.dateAccessibilityLabel())
    }

    // MARK: - ADR 0031 rule 7: the date format

    func testDateFormatGivesTheSameDayInEachTimeZone() throws {
        let day = RelayPublicationDay(year: 2026, month: 11, day: 12)
        let saved = NSTimeZone.default
        defer { NSTimeZone.default = saved }
        for zone in ["Pacific/Kiritimati", "Pacific/Pago_Pago"] {
            NSTimeZone.default = try XCTUnwrap(TimeZone(identifier: zone))
            XCTAssertEqual(day.shownText(locale: Locale(identifier: "en_US")), "Nov 12, 2026", zone)
        }
    }
}
