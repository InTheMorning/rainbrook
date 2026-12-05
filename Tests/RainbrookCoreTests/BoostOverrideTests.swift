import Foundation
import XCTest
@testable import RainbrookCore

/// ADR 0036 §Overrides.
final class BoostOverrideTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        suiteName = "BoostOverrideTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    private var release: BoostOverrideTarget { .release(feedGuid: "feed") }
    private var station: BoostOverrideTarget { .station(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!) }

    func testReleaseThenStationThenDefault() {
        let values = BoostOverrides(defaults: defaults)
        values.set(.amount(400), for: release, name: "Release")
        values.set(.amount(200), for: station, name: "Station")
        XCTAssertEqual(values.amount(permitted: true, release: release, station: station, defaultAmount: 100), .amount(400))
        XCTAssertEqual(values.amount(permitted: true, release: nil, station: station, defaultAmount: 100), .amount(200))
        XCTAssertEqual(values.amount(permitted: true, release: nil, station: nil, defaultAmount: 100), .amount(100))
    }

    func testWrongTargetKindInPositionIsIgnored() {
        let values = BoostOverrides(defaults: defaults)
        values.set(.amount(500), for: station, name: "Station")
        XCTAssertEqual(values.amount(permitted: true, release: station, station: nil, defaultAmount: 100), .amount(100))
    }

    func testNotPermittedTakesPrecedenceOverOverrides() {
        let values = BoostOverrides(defaults: defaults)
        values.set(.amount(500), for: release, name: "Release")
        XCTAssertEqual(values.amount(permitted: false, release: release, station: station, defaultAmount: 100), .notPermitted)
    }

    func testNeverReleaseWinsAndDoesNotChangeManualBoostAmount() {
        let settings = BoostSettings(defaults: defaults)
        settings.amountSats = 250
        let values = BoostOverrides(defaults: defaults)
        values.set(.never, for: release, name: "Release")
        values.set(.amount(500), for: station, name: "Station")
        XCTAssertEqual(values.amount(permitted: true, release: release, station: station, defaultAmount: 100), .never(release))
        XCTAssertEqual(BoostSettings(defaults: defaults).amountSats, 250)
    }

    func testSetRemovalValidationPersistenceAndPosition() {
        let values = BoostOverrides(defaults: defaults)
        XCTAssertTrue(values.set(.amount(100), for: release, name: "Release"))
        XCTAssertTrue(values.set(.amount(300), for: station, name: "Station"))
        XCTAssertFalse(values.set(.amount(0), for: release, name: "Invalid"))
        XCTAssertFalse(values.set(.amount(100_001), for: release, name: "Invalid"))
        XCTAssertTrue(values.set(.amount(250), for: release, name: "Changed"))
        XCTAssertEqual(BoostOverrides(defaults: defaults).all.map(\.target), [release, station])
        XCTAssertEqual(BoostOverrides(defaults: defaults).all[0].name, "Changed")
        XCTAssertTrue(values.set(nil, for: release, name: "Release"))
        XCTAssertEqual(values.all.map(\.target), [station])
    }

    func testInvalidStoredAmountIsDroppedAndBadDataGivesEmptyList() throws {
        let valid = BoostOverride(target: release, name: "Release", choice: .amount(100))
        let invalid = BoostOverride(target: station, name: "Station", choice: .amount(100_001))
        let encoder = JSONEncoder()
        defaults.set(try encoder.encode([valid, invalid]), forKey: "rainbrook.autoBoost.overrides")
        XCTAssertEqual(BoostOverrides(defaults: defaults).all, [valid])
        defaults.set(Data("not json".utf8), forKey: "rainbrook.autoBoost.overrides")
        XCTAssertEqual(BoostOverrides(defaults: defaults).all, [])
    }
}

extension BoostOverrideTests {
    func testOnDemandTargetIsOnlyTheRelease() {
        XCTAssertEqual(BoostOverrides.onDemandTargets(feedGuid: "feed"), .release(feedGuid: "feed"))
    }

    // ADR 0040 item 29: the first read deletes stored artist overrides.
    func testStoredArtistOverrideIsDeletedWithoutLosingOtherOverrides() throws {
        let data = Data("""
        [
          {"target":{"release":{"feedGuid":"feed"}},"name":"Release","choice":{"amount":{"_0":100}}},
          {"target":{"artistName":{"key":"Miles Davis"}},"name":"Artist","choice":{"never":{}}},
          {"target":{"station":{"id":"00000000-0000-0000-0000-000000000001"}},"name":"Station","choice":{"amount":{"_0":300}}}
        ]
        """.utf8)
        let key = "rainbrook.autoBoost.overrides"
        defaults.set(data, forKey: key)
        let values = BoostOverrides(defaults: defaults).all
        XCTAssertEqual(values, [
            BoostOverride(target: release, name: "Release", choice: .amount(100)),
            BoostOverride(target: station, name: "Station", choice: .amount(300))
        ])
        let cleaned = try XCTUnwrap(defaults.data(forKey: key))
        XCTAssertFalse(String(decoding: cleaned, as: UTF8.self).contains("artistName"))
        XCTAssertEqual(try JSONDecoder().decode([BoostOverride].self, from: cleaned), values)
    }
}
