import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LiveStartTimeTests: XCTestCase {
    func testStartTimeUsesTheOffsetAtEachInstant() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/Montreal"))
        let now = try date("2026-03-08T06:50:00Z")
        let start = try date("2026-03-08T07:30:00Z")
        let time = liveStartTime(start: Int64(start.timeIntervalSince1970), now: now,
                                 locale: Locale(identifier: "en-GB"), timeZone: zone)
        XCTAssertEqual(time.startUnix, Int64(start.timeIntervalSince1970))
        XCTAssertEqual(time.nowUnix, Int64(now.timeIntervalSince1970))
        XCTAssertEqual(time.startOffsetSeconds, -4 * 3_600)
        XCTAssertEqual(time.nowOffsetSeconds, -5 * 3_600)
        XCTAssertEqual(time.clock, "03:30")
        XCTAssertEqual(startTimeText(start: time, language: "en-GB"), "Today 03:30 · in 40 min")
    }

    func testThreeFormsInEnglishAndFrench() throws {
        let now = try date("2026-12-26T19:20:00Z")
        let zone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let cases = [
            ("2026-12-26T20:00:00Z", "Today 20:00 · in 40 min", "Aujourd’hui 20:00 · dans 40 min"),
            ("2026-12-27T18:00:00Z", "Tomorrow 18:00", "Demain 18:00"),
            ("2027-01-02T21:00:00Z", "Sat 2 Jan 21:00", "sam. 2 janv. 21:00")
        ]
        for (instant, english, french) in cases {
            let start = Int64(try date(instant).timeIntervalSince1970)
            for (language, expected) in [("en-GB", english), ("fr", french)] {
                let time = liveStartTime(start: start, now: now, locale: Locale(identifier: language), timeZone: zone)
                XCTAssertEqual(startTimeText(start: time, language: language), expected)
            }
        }
    }

    private func date(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }
}
