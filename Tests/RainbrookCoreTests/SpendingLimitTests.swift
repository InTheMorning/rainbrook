import Foundation
import XCTest
@testable import MusicIndexFFI
import RainbrookCore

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

    func testStoreWithNoStoredValueGivesNoLimit() {
        let store = SpendingLimitStore(defaults: defaults)
        XCTAssertEqual(store.limit.daily, .noLimit)
        XCTAssertEqual(store.storedDailySats, 1000)
    }

    func testStoreKeepsAStoredChoice() {
        SpendingLimitStore(defaults: defaults).setDailyLimit(.sats(sats: 2500))
        XCTAssertEqual(SpendingLimitStore(defaults: defaults).limit.daily, .sats(sats: 2500))
    }

    func testStoreUnknownStoredValueUsesDefault() {
        defaults.set(0, forKey: "rainbrook.dailyLimitSats")
        XCTAssertEqual(SpendingLimitStore(defaults: defaults).limit.daily, .sats(sats: 1000))
        defaults.set(1_000_001, forKey: "rainbrook.dailyLimitSats")
        XCTAssertEqual(SpendingLimitStore(defaults: defaults).limit.daily, .sats(sats: 1000))
        defaults.set(750, forKey: "rainbrook.dailyLimitSats")
        XCTAssertEqual(SpendingLimitStore(defaults: defaults).limit.daily, .sats(sats: 750))
    }

    func testStoreKeepsNoLimitAndStoredAmountSeparately() {
        let store = SpendingLimitStore(defaults: defaults)
        store.setDailyLimit(.noLimit)
        XCTAssertEqual(store.limit.daily, .noLimit)
        store.setDailyLimit(.sats(sats: 750))
        XCTAssertEqual(store.limit.daily, .sats(sats: 750))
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
