import Foundation
import XCTest
@testable import MusicIndexFFI
import RainbrookCore

/// ADR 0047 §Overrides.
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
    private var station: BoostOverrideTarget { .station(id: "00000000-0000-0000-0000-000000000001") }

    func testSetRemovalValidationPersistenceAndPosition() {
        let values = BoostOverrides(defaults: defaults)
        XCTAssertTrue(values.set(.amount(sats: 100), for: release, name: "Release"))
        XCTAssertTrue(values.set(.amount(sats: 300), for: station, name: "Station"))
        XCTAssertFalse(values.set(.amount(sats: 0), for: release, name: "Invalid"))
        XCTAssertFalse(values.set(.amount(sats: 100_001), for: release, name: "Invalid"))
        XCTAssertTrue(values.set(.amount(sats: 250), for: release, name: "Changed"))
        XCTAssertEqual(BoostOverrides(defaults: defaults).all.map(\.target), [release, station])
        XCTAssertEqual(BoostOverrides(defaults: defaults).all[0].name, "Changed")
        XCTAssertTrue(values.set(nil, for: release, name: "Release"))
        XCTAssertEqual(values.all.map(\.target), [station])
    }

    func testInvalidStoredAmountIsDroppedAndBadDataGivesEmptyList() throws {
        // The stored JSON form of the app before the binding change.
        let valid = BoostOverride(target: release, name: "Release", choice: .amount(sats: 100))
        defaults.set(Data("""
        [
          {"target":{"release":{"feedGuid":"feed"}},"name":"Release","choice":{"amount":{"_0":100}}},
          {"target":{"station":{"id":"00000000-0000-0000-0000-000000000001"}},"name":"Station","choice":{"amount":{"_0":100001}}}
        ]
        """.utf8), forKey: "rainbrook.autoBoost.overrides")
        XCTAssertEqual(BoostOverrides(defaults: defaults).all, [valid])
        defaults.set(Data("not json".utf8), forKey: "rainbrook.autoBoost.overrides")
        XCTAssertEqual(BoostOverrides(defaults: defaults).all, [])
    }
}

extension BoostOverrideTests {
    // ADR 0048 item 29: the first read deletes stored artist overrides.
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
            BoostOverride(target: release, name: "Release", choice: .amount(sats: 100)),
            BoostOverride(target: station, name: "Station", choice: .amount(sats: 300))
        ])
        let cleaned = try XCTUnwrap(defaults.data(forKey: key))
        XCTAssertFalse(String(decoding: cleaned, as: UTF8.self).contains("artistName"))
        XCTAssertEqual(BoostOverrides(defaults: defaults).all, values)
    }
}

extension BoostOverrideTests {
    /// Operator choice of 2026-12-18 (boost task 004): a live item plays while "home HLS" is selected. The override of
    /// "home HLS" does not apply, so the boost uses the release amount or the default amount.
    func testOverrideOfASelectedStationDoesNotApplyToALiveItem() {
        let homeHLS = "00000000-0000-0000-0000-000000000001"
        let values = BoostOverrides(defaults: defaults)
        XCTAssertTrue(values.set(.never, for: .station(id: homeHLS), name: "home HLS"))
        let stationPlays = BoostShowState.stationPlays(transportIsTrack: false, liveItemPlays: true, state: .playing)
        let target = BoostOverrides.stationTarget(selectedStationID: homeHLS, stationPlays: stationPlays)
        XCTAssertNil(target)

        XCTAssertEqual(
            values.amount(permitted: true, release: release, station: target, defaultAmount: 100),
            .amount(sats: 100)
        )
        XCTAssertTrue(values.set(.amount(sats: 250), for: release, name: "Release"))
        XCTAssertEqual(
            values.amount(permitted: true, release: release, station: target, defaultAmount: 100),
            .amount(sats: 250)
        )
    }

    /// The override of the station applies when that station plays.
    func testOverrideOfTheStationThatPlaysApplies() {
        let homeHLS = "00000000-0000-0000-0000-000000000001"
        let values = BoostOverrides(defaults: defaults)
        XCTAssertTrue(values.set(.never, for: .station(id: homeHLS), name: "home HLS"))
        let stationPlays = BoostShowState.stationPlays(transportIsTrack: false, liveItemPlays: false, state: .playing)
        let target = BoostOverrides.stationTarget(selectedStationID: homeHLS, stationPlays: stationPlays)
        XCTAssertEqual(target, .station(id: homeHLS))

        XCTAssertEqual(
            values.amount(permitted: true, release: nil, station: target, defaultAmount: 100),
            .never(target: .station(id: homeHLS))
        )
    }
}
