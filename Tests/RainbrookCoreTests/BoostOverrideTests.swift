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
    // ADR 0058 item 29: the first read deletes stored artist overrides.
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

    /// ADR 0047 §Where auto-boost applies: a track pays, and an episode pays only when it has no songs
    /// and **Episodes without songs** is on.
    func testAnEpisodePaysOnlyWithoutSongsAndWithTheSwitchOn() throws {
        let body = Data("""
        {"data":{"title":"Item","feed_guid":"feed","track_guid":"item","payment_routes":[
          {"route_type":"node","address":"020000000000000000000000000000000000000000000000000000000000000001","split":100}
        ]}}
        """.utf8)
        let payload = try XCTUnwrap(boostReadTrackValue(bytes: body, playId: "play")?.payload)
        let values = BoostOverrides(defaults: defaults)
        XCTAssertTrue(values.set(.amount(sats: 500), for: release, name: "Release"))

        func pays(_ group: MediumGroup, feed: String = "feed", medium: String? = nil,
                  hasSongs: Bool? = nil, switchOn: Bool = false) throws -> Bool {
            let item = QueueItem(group: group, feedGuid: feed, trackGuid: "item", title: "Item",
                                 audioURL: try XCTUnwrap(URL(string: "https://example.org/a.mp3")))
            let decision = boostDecideOnDemand(
                enabled: true,
                amount: values.onDemandAmount(
                    item: item, privateMedium: medium, hasSongs: hasSongs, episodesWithoutSongs: switchOn,
                    release: release, defaultAmount: 100
                ),
                payload: payload, paidBlocks: [], limit: SpendingLimit(daily: .noLimit, spentSats: 0, day: "2026-12-22"),
                day: "2026-12-22",
                moment: PlayMoment(playId: "play", itemId: "item", playedSeconds: 600, durationSeconds: 600),
                minimumPlaySeconds: 60, paidSongs: nil
            )
            if case .pay = decision { return true }
            XCTAssertEqual(decision, .skip(reason: .outOfScope))
            return false
        }

        XCTAssertTrue(try pays(.music))
        XCTAssertFalse(try pays(.podcast))
        XCTAssertTrue(try pays(.music, feed: "private:1", medium: "music"))
        XCTAssertFalse(try pays(.music, feed: "private:1", medium: "podcast"))
        XCTAssertFalse(try pays(.music, feed: "private:1", medium: nil))
        for (group, feed) in [(MediumGroup.podcast, "feed"), (.music, "private:1")] {
            XCTAssertTrue(try pays(group, feed: feed, medium: "podcast", hasSongs: false, switchOn: true))
            XCTAssertFalse(try pays(group, feed: feed, medium: "podcast", hasSongs: false, switchOn: false))
            XCTAssertFalse(try pays(group, feed: feed, medium: "podcast", hasSongs: true, switchOn: true))
            XCTAssertFalse(try pays(group, feed: feed, medium: "podcast", hasSongs: nil, switchOn: true))
        }
        XCTAssertEqual(values.onDemandAmount(item: nil, privateMedium: nil, hasSongs: nil, episodesWithoutSongs: true,
                                             release: nil, defaultAmount: 100), .notPermitted)
    }
}
