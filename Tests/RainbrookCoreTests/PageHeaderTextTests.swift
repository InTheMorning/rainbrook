import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class PageHeaderTextTests: XCTestCase {
    private let time: Int64 = 1764892800
    private let utc = TimeZone(secondsFromGMT: 0)!

    func testDatePartsAndLocales() {
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(PageHeaderText.date(unixSecs: time, part: nil, locale: us, timeZone: utc), "Dec 5, 2025")
        XCTAssertEqual(PageHeaderText.date(unixSecs: time, part: nil, locale: Locale(identifier: "en_GB"),
                                           timeZone: utc), "5 Dec 2025")
        XCTAssertEqual(PageHeaderText.date(unixSecs: time, part: .year, locale: us, timeZone: utc), "2025")
        XCTAssertEqual(PageHeaderText.date(unixSecs: time, part: .monthYear, locale: us, timeZone: utc), "Dec 2025")
    }

    func testReaderTimeZoneChangesTheDay() {
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(PageHeaderText.date(unixSecs: time, part: nil, locale: us,
                                           timeZone: TimeZone(secondsFromGMT: -3600)!), "Dec 4, 2025")
        XCTAssertEqual(PageHeaderText.date(unixSecs: time, part: nil, locale: us,
                                           timeZone: TimeZone(secondsFromGMT: 3600)!), "Dec 5, 2025")
    }

    func testMetadataUsesTheCrateWords() {
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(PageHeaderText.metadata(releaseMetadataLine(typeWord: "Album", releaseDate: time)!,
                                               locale: us, timeZone: utc), "Album · 2025")
        XCTAssertEqual(PageHeaderText.metadata(playlistMetadataLine(updated: time, language: "en"),
                                               locale: us, timeZone: utc), "Playlist · updated Dec 2025")
        XCTAssertEqual(PageHeaderText.metadata(playlistMetadataLine(updated: nil, language: "en"),
                                               locale: us, timeZone: utc), "Playlist")
    }

    func testBarTitleFollowsHeaderVisibility() {
        XCTAssertNil(PageHeaderText.barTitle(pageTitle: "Album", headerTitleVisible: true))
        XCTAssertEqual(PageHeaderText.barTitle(pageTitle: "Album", headerTitleVisible: false), "Album")
    }
}
