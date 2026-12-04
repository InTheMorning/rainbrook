import Foundation
import XCTest
@testable import RainbrookCore

final class SpendingLimitTests: XCTestCase {
    private let today = "2026-10-04"
    private let yesterday = "2026-10-03"
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        suiteName = "SpendingLimitTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testDefaultDailyLimitIsNoLimitAndFallbackIsOneThousand() {
        XCTAssertEqual(SpendingLimit.defaultDailyLimit, .noLimit)
        XCTAssertEqual(SpendingLimit.fallbackDailySats, 1000)
    }

    func testPermitsAnAmountThatFits() {
        let limit = SpendingLimit(daily: .sats(1000), spentSats: 0, day: today)
        XCTAssertTrue(limit.permits(1000, on: today))
    }

    func testPermitsRejectsAnAmountThatDoesNotFit() {
        let limit = SpendingLimit(daily: .sats(1000), spentSats: 800, day: today)
        XCTAssertFalse(limit.permits(201, on: today))
    }

    func testPermitsRejectsZero() {
        let limit = SpendingLimit(daily: .sats(1000), spentSats: 0, day: today)
        XCTAssertFalse(limit.permits(0, on: today))
    }

    func testRecordingAddsAmountsOnTheSameDay() {
        let limit = SpendingLimit(daily: .sats(1000), spentSats: 200, day: today)
        let updated = limit.recording(300, on: today)
        XCTAssertEqual(updated.spentSats, 500)
        XCTAssertEqual(updated.day, today)
    }

    func testRemainingOnANewDayIsTheFullDailyLimit() {
        let limit = SpendingLimit(daily: .sats(1000), spentSats: 900, day: yesterday)
        XCTAssertEqual(limit.remaining(on: today), 1000)
    }

    func testRecordingOnANewDayStartsFromTheAmount() {
        let limit = SpendingLimit(daily: .sats(1000), spentSats: 900, day: yesterday)
        let updated = limit.recording(300, on: today)
        XCTAssertEqual(updated.spentSats, 300)
        XCTAssertEqual(updated.day, today)
    }

    func testRemainingNeverGoesBelowZero() {
        let limit = SpendingLimit(daily: .sats(1000), spentSats: 1500, day: today)
        XCTAssertEqual(limit.remaining(on: today), 0)
    }

    func testDayKeyGivesTheFixedDateInTheFixedTimeZone() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let date = calendar.date(from: DateComponents(year: 2026, month: 10, day: 4, hour: 12))!
        XCTAssertEqual(SpendingLimit.dayKey(for: date, calendar: calendar), "2026-10-04")
    }

    func testStoreWithNoStoredValueGivesNoLimit() {
        let store = SpendingLimitStore(defaults: defaults)
        XCTAssertEqual(store.limit.daily, .noLimit)
        XCTAssertEqual(store.storedDailySats, 1000)
    }

    func testStoreKeepsAStoredChoice() {
        SpendingLimitStore(defaults: defaults).setDailyLimit(.sats(2500))
        XCTAssertEqual(SpendingLimitStore(defaults: defaults).limit.daily, .sats(2500))
    }

    func testStoreUnknownStoredValueUsesDefault() {
        defaults.set(0, forKey: "rainbrook.dailyLimitSats")
        XCTAssertEqual(SpendingLimitStore(defaults: defaults).limit.daily, .sats(1000))
        defaults.set(1_000_001, forKey: "rainbrook.dailyLimitSats")
        XCTAssertEqual(SpendingLimitStore(defaults: defaults).limit.daily, .sats(1000))
        defaults.set(750, forKey: "rainbrook.dailyLimitSats")
        XCTAssertEqual(SpendingLimitStore(defaults: defaults).limit.daily, .sats(750))
    }

    func testNoLimitPermitsPositiveAmountsAndHasNoRemainingValue() {
        let limit = SpendingLimit(daily: .noLimit, spentSats: 20_000_000, day: today)
        XCTAssertTrue(limit.permits(1, on: today))
        XCTAssertTrue(limit.permits(10_000_000, on: today))
        XCTAssertFalse(limit.permits(0, on: today))
        XCTAssertNil(limit.remaining(on: today))
    }

    func testStoreKeepsNoLimitAndStoredAmountSeparately() {
        let store = SpendingLimitStore(defaults: defaults)
        store.setDailyLimit(.noLimit)
        XCTAssertEqual(store.limit.daily, .noLimit)
        store.setDailyLimit(.sats(750))
        XCTAssertEqual(store.limit.daily, .sats(750))
        store.setDailyLimit(.noLimit)
        XCTAssertEqual(defaults.object(forKey: "rainbrook.dailyLimitSats") as? Int, 750)
        XCTAssertEqual(store.storedDailySats, 750)
        XCTAssertEqual(store.limit.daily, .noLimit)
    }

    func testStoreRecordPersistsTheSpentAmount() {
        let store = SpendingLimitStore(defaults: defaults)
        store.record(300, on: "2026-10-04")
        store.record(200, on: "2026-10-04")
        XCTAssertEqual(store.limit.spentSats, 500)
        XCTAssertEqual(store.limit.day, "2026-10-04")
    }

    func testStoreRecordOnANewDayResetsTheSpentAmount() {
        let store = SpendingLimitStore(defaults: defaults)
        store.record(900, on: "2026-10-03")
        store.record(100, on: "2026-10-04")
        XCTAssertEqual(store.limit.spentSats, 100)
        XCTAssertEqual(store.limit.day, "2026-10-04")
    }
}
