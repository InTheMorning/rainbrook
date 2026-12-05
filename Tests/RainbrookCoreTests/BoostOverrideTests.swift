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
    private var artist: BoostOverrideTarget { .artistName(key: "Miles Davis") }
    private var publisher: BoostOverrideTarget { .artistPublisher(feedGuid: "publisher") }
    private var station: BoostOverrideTarget { .station(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!) }

    func testMostSpecificTargetWinsAndChecksBothArtistKinds() {
        let values = BoostOverrides(defaults: defaults)
        values.set(.amount(400), for: release, name: "Release")
        values.set(.amount(300), for: artist, name: "Artist")
        values.set(.amount(200), for: station, name: "Station")
        XCTAssertEqual(values.amount(permitted: true, release: release, artist: artist, station: station, defaultAmount: 100), .amount(400))
        XCTAssertEqual(values.amount(permitted: true, release: nil, artist: artist, station: station, defaultAmount: 100), .amount(300))
        XCTAssertEqual(values.amount(permitted: true, release: nil, artist: publisher, station: station, defaultAmount: 100), .amount(200))
        XCTAssertEqual(values.amount(permitted: true, release: nil, artist: nil, station: station, defaultAmount: 100), .amount(200))
        XCTAssertEqual(values.amount(permitted: true, release: nil, artist: nil, station: nil, defaultAmount: 100), .amount(100))
    }

    func testWrongTargetKindInPositionIsIgnored() {
        let values = BoostOverrides(defaults: defaults)
        values.set(.amount(500), for: station, name: "Station")
        XCTAssertEqual(values.amount(permitted: true, release: station, artist: nil, station: nil, defaultAmount: 100), .amount(100))
    }

    func testNotPermittedTakesPrecedenceOverOverrides() {
        let values = BoostOverrides(defaults: defaults)
        values.set(.amount(500), for: release, name: "Release")
        XCTAssertEqual(values.amount(permitted: false, release: release, artist: nil, station: station, defaultAmount: 100), .notPermitted)
    }

    func testNeverArtistWinsAndDoesNotChangeManualBoostAmount() {
        let settings = BoostSettings(defaults: defaults)
        settings.amountSats = 250
        let values = BoostOverrides(defaults: defaults)
        values.set(.never, for: artist, name: "Artist")
        values.set(.amount(500), for: station, name: "Station")
        XCTAssertEqual(values.amount(permitted: true, release: nil, artist: artist, station: station, defaultAmount: 100), .never(artist))
        XCTAssertEqual(BoostSettings(defaults: defaults).amountSats, 250)
    }

    func testSetRemovalValidationPersistenceAndPosition() {
        let values = BoostOverrides(defaults: defaults)
        XCTAssertTrue(values.set(.amount(100), for: release, name: "Release"))
        XCTAssertTrue(values.set(.amount(200), for: artist, name: "Artist"))
        XCTAssertTrue(values.set(.amount(300), for: station, name: "Station"))
        XCTAssertFalse(values.set(.amount(0), for: artist, name: "Invalid"))
        XCTAssertFalse(values.set(.amount(100_001), for: artist, name: "Invalid"))
        XCTAssertTrue(values.set(.amount(250), for: artist, name: "Changed"))
        XCTAssertEqual(BoostOverrides(defaults: defaults).all.map(\.target), [release, artist, station])
        XCTAssertEqual(BoostOverrides(defaults: defaults).all[1].name, "Changed")
        XCTAssertTrue(values.set(nil, for: release, name: "Release"))
        XCTAssertEqual(values.all.map(\.target), [artist, station])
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
    // ADR 0036 §Overrides item 11.
    func testOnDemandTargetsPreferPublisherThenSortedFollowedName() {
        let feeds: [Follow: [String]] = [
            Follow(kind: .artistName, key: "z", name: "Z"): ["feed"],
            Follow(kind: .artistName, key: "a", name: "A"): ["feed"],
            Follow(kind: .artistPublisher, key: "0", name: "Publisher"): ["feed"],
            Follow(kind: .artistName, key: "0", name: "Other"): ["other"]
        ]
        let targets = BoostOverrides.onDemandTargets(feedGuid: "feed", publisherFeedGuid: "publisher", followedArtistFeeds: feeds)
        XCTAssertEqual(targets.release, .release(feedGuid: "feed"))
        XCTAssertEqual(targets.artist, .artistPublisher(feedGuid: "publisher"))
        for publisher in [nil, ""] as [String?] {
            XCTAssertEqual(BoostOverrides.onDemandTargets(feedGuid: "feed", publisherFeedGuid: publisher, followedArtistFeeds: feeds).artist,
                           .artistName(key: "a"))
        }
        XCTAssertNil(BoostOverrides.onDemandTargets(feedGuid: "missing", publisherFeedGuid: nil, followedArtistFeeds: feeds).artist)
    }
}
