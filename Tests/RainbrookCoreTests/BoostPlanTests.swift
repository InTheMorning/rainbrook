import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class BoostPlanTests: XCTestCase {
    private let day = "2026-10-06"
    private let track = RelayTrackDisplay.fixture(artist: "Miles Davis", title: "So What", artwork: nil)
    private let otherTrack = RelayTrackDisplay.fixture(artist: "Miles Davis", title: "Blue in Green", artwork: nil)

    private func pairing() -> BoostPairing {
        let json = """
        {
            "title": "So What",
            "eventGuid": "event-1",
            "blockGuid": "block-1",
            "feedGuid": "feed-1",
            "itemGuid": "item-1",
            "value": { "destinations": [
                { "type": "lnaddress", "address": "artist@merchant.io", "split": 100 }
            ] }
        }
        """
        var pairing = BoostPairing()
        pairing.receive(try! decodeLiveValue(body: Data(json.utf8))!)
        return pairing
    }

    /// A payload whose episode shares total more than 100 %.
    private func feeOverPairing() -> BoostPairing {
        let json = """
        {
            "title": "So What",
            "eventGuid": "event-1",
            "blockGuid": "block-1",
            "value": { "destinations": [
                { "type": "lnaddress", "address": "artist@merchant.io", "split": 100 },
                { "type": "lnaddress", "address": "app@merchant.io", "split": 150, "fee": true }
            ] }
        }
        """
        var pairing = BoostPairing()
        pairing.receive(try! decodeLiveValue(body: Data(json.utf8))!)
        return pairing
    }

    private var openLimit: SpendingLimit {
        SpendingLimit(daily: .sats(1000), spentSats: 0, day: day)
    }

    private var usedLimit: SpendingLimit {
        SpendingLimit(daily: .sats(1000), spentSats: 950, day: day)
    }

    private func decide(
        enabled: Bool = true, amountSats: Int = 100, track: RelayTrackDisplay?,
        pairing: BoostPairing, paidBlocks: Set<String> = [], limit: SpendingLimit,
        playedSeconds: Double = 120, minimumPlaySeconds: Int = 0,
        inScope: Bool = true, paidSongs: DailySongRecord? = nil
    ) -> BoostDecision {
        BoostPlan.decide(
            enabled: enabled, amountSats: amountSats, track: track, pairing: pairing,
            paidBlocks: paidBlocks, limit: limit, day: day,
            playedSeconds: playedSeconds, minimumPlaySeconds: minimumPlaySeconds,
            inScope: inScope, paidSongs: paidSongs
        )
    }

    func testDisabledSkips() {
        XCTAssertEqual(decide(enabled: false, track: track, pairing: pairing(), limit: openLimit), .skip(.disabled))
    }

    func testNoTrackSkips() {
        XCTAssertEqual(decide(track: nil, pairing: pairing(), limit: openLimit), .skip(.noTrack))
    }

    func testNoPayloadSkips() {
        XCTAssertEqual(decide(track: otherTrack, pairing: pairing(), limit: openLimit), .skip(.noPayload))
    }

    func testPaidBlockSkips() {
        XCTAssertEqual(
            decide(track: track, pairing: pairing(), paidBlocks: ["block-1"], limit: openLimit),
            .skip(.alreadyPaid)
        )
    }

    func testOutOfScopeSkipsAfterDisabledCheck() {
        XCTAssertEqual(
            decide(track: track, pairing: pairing(), limit: openLimit, inScope: false), .skip(.outOfScope)
        )
        XCTAssertEqual(
            decide(enabled: false, track: track, pairing: pairing(), limit: openLimit, inScope: false),
            .skip(.disabled)
        )
    }

    func testPaidSongSkipsOnlyForTheSameDayAndKnownIdentity() {
        var record = DailySongRecord()
        record.insert("feed-1 item-1", on: day)
        XCTAssertEqual(
            decide(track: track, pairing: pairing(), limit: openLimit, paidSongs: record), .skip(.songPaidToday)
        )
        var earlier = DailySongRecord()
        earlier.insert("feed-1 item-1", on: "2026-10-05")
        XCTAssertNotEqual(
            decide(track: track, pairing: pairing(), limit: openLimit, paidSongs: earlier), .skip(.songPaidToday)
        )
        XCTAssertNotEqual(
            decide(track: track, pairing: pairing(), limit: openLimit, paidSongs: nil), .skip(.songPaidToday)
        )
        var noItem = BoostPairing()
        let json = """
        {"title":"So What","eventGuid":"event-1","blockGuid":"block-1","feedGuid":"feed-1",
         "value":{"destinations":[{"type":"lnaddress","address":"artist@merchant.io","split":100}]}}
        """
        noItem.receive(try! decodeLiveValue(body: Data(json.utf8))!)
        XCTAssertNotEqual(
            decide(track: track, pairing: noItem, limit: openLimit, paidSongs: record), .skip(.songPaidToday)
        )
    }

    func testOverDailyLimitSkipsWithRemainingSats() {
        XCTAssertEqual(
            decide(track: track, pairing: pairing(), limit: usedLimit),
            .skip(.overDailyLimit(remainingSats: 50))
        )
    }

    func testDailyLimitStopsAnOverrideAmount() {
        let suite = "BoostPlanTests.override.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let overrides = BoostOverrides(defaults: defaults)
        let target = BoostOverrideTarget.release(feedGuid: "feed-1")
        XCTAssertTrue(overrides.set(.amount(200), for: target, name: "Release"))
        guard case .amount(let overrideAmount) = overrides.amount(
            permitted: true, release: target, station: nil, defaultAmount: 100
        ) else { return XCTFail("Expected override amount") }
        XCTAssertEqual(
            decide(amountSats: overrideAmount, track: track, pairing: pairing(), limit: usedLimit),
            .skip(.overDailyLimit(remainingSats: 50))
        )
    }

    func testNoLimitPaysEvenWhenSpentTotalIsLarge() {
        let noLimit = SpendingLimit(daily: .noLimit, spentSats: 10_000_000, day: day)
        guard case .pay = decide(track: track, pairing: pairing(), limit: noLimit) else {
            return XCTFail("No limit must permit the boost")
        }
    }

    func testNoLimitWithZeroAmountDoesNotGiveOverDailyLimit() {
        let noLimit = SpendingLimit(daily: .noLimit, spentSats: 0, day: day)
        XCTAssertEqual(decide(amountSats: 0, track: track, pairing: pairing(), limit: noLimit), .skip(.nothingToPay))
    }

    func testFeeOverOneHundredPercentUsesTheSharesMethod() {
        guard case .pay(_, let parts) = decide(track: track, pairing: feeOverPairing(), limit: openLimit) else { return XCTFail("Expected parts") }
        XCTAssertEqual(parts.map(\.msat), [40_000, 60_000])
    }

    func testPayGivesThePayloadAndTheParts() {
        let pairing = pairing()
        let payload = pairing.payload(for: track)!

        XCTAssertEqual(
            decide(track: track, pairing: pairing, limit: openLimit),
            .pay(payload: payload, parts: [BoostPart(destination: payload.destinations[0], sats: 100)])
        )
    }

    // MARK: - The minimum play time (ADR 0047 §The minimum play time)

    func testPlayedSecondsBelowTheMinimumGivesTooShort() {
        XCTAssertEqual(
            decide(track: track, pairing: pairing(), limit: openLimit, playedSeconds: 59.5, minimumPlaySeconds: 60),
            .skip(.tooShort(minimumSeconds: 60))
        )
    }

    func testPlayedSecondsEqualToTheMinimumGivesPay() {
        let pairing = pairing()
        let payload = pairing.payload(for: track)!

        XCTAssertEqual(
            decide(track: track, pairing: pairing, limit: openLimit, playedSeconds: 60.0, minimumPlaySeconds: 60),
            .pay(payload: payload, parts: [BoostPart(destination: payload.destinations[0], sats: 100)])
        )
    }

    func testMinimumOfZeroGivesPayForAVeryShortPlay() {
        let pairing = pairing()
        let payload = pairing.payload(for: track)!

        XCTAssertEqual(
            decide(track: track, pairing: pairing, limit: openLimit, playedSeconds: 1, minimumPlaySeconds: 0),
            .pay(payload: payload, parts: [BoostPart(destination: payload.destinations[0], sats: 100)])
        )
    }

    func testNoPayloadSkipsBeforeTheMinimumPlayTimeCheck() {
        XCTAssertEqual(
            decide(track: otherTrack, pairing: pairing(), limit: openLimit, playedSeconds: 10, minimumPlaySeconds: 60),
            .skip(.noPayload)
        )
    }

    func testRuleOrder() {
        // In each step, all subsequent rules also stop the boost. The first rule that stops it gives the result.
        XCTAssertEqual(
            decide(enabled: false, track: nil, pairing: BoostPairing(), paidBlocks: ["block-1"], limit: usedLimit),
            .skip(.disabled)
        )
        XCTAssertEqual(
            decide(track: nil, pairing: feeOverPairing(), paidBlocks: ["block-1"], limit: usedLimit),
            .skip(.noTrack)
        )
        XCTAssertEqual(
            decide(track: otherTrack, pairing: feeOverPairing(), paidBlocks: ["block-1"], limit: usedLimit),
            .skip(.noPayload)
        )
        XCTAssertEqual(
            decide(track: track, pairing: feeOverPairing(), paidBlocks: ["block-1"], limit: usedLimit),
            .skip(.alreadyPaid)
        )
        XCTAssertEqual(
            decide(track: track, pairing: feeOverPairing(), limit: usedLimit),
            .skip(.overDailyLimit(remainingSats: 50))
        )
        XCTAssertEqual(
            decide(track: track, pairing: feeOverPairing(), limit: openLimit),
            .pay(payload: feeOverPairing().payload(for: track)!, parts: BoostSplit.parts(amountSats: 100, destinations: feeOverPairing().payload(for: track)!.destinations))
        )
    }

    // MARK: - Manual boost

    private func decideManual(track: RelayTrackDisplay?, pairing: BoostPairing) -> BoostDecision {
        BoostPlan.decideManual(amountSats: 100, target: track.map(ManualBoostTarget.station), pairing: pairing)
    }

    func testManualNoTrackSkips() {
        XCTAssertEqual(decideManual(track: nil, pairing: pairing()), .skip(.noTrack))
    }

    func testManualNoPayloadSkips() {
        XCTAssertEqual(decideManual(track: otherTrack, pairing: pairing()), .skip(.noPayload))
    }

    func testManualPaysSharesWhoseTotalIsOverOneHundredPercent() {
        guard case .pay(_, let parts) = decideManual(track: track, pairing: feeOverPairing()) else { return XCTFail("Expected parts") }
        XCTAssertEqual(parts.map(\.msat), [40_000, 60_000])
    }

    func testManualPayGivesThePayloadAndTheParts() {
        let pairing = pairing()
        let payload = pairing.payload(for: track)!

        XCTAssertEqual(
            decideManual(track: track, pairing: pairing),
            .pay(payload: payload, parts: [BoostPart(destination: payload.destinations[0], sats: 100)])
        )
    }

    func testManualPaysWhereAutoBoostStopsForThePaidBlockAndTheDailyLimit() {
        let pairing = pairing()
        let payload = pairing.payload(for: track)!

        // The same inputs stop an auto-boost.
        XCTAssertEqual(
            decide(track: track, pairing: pairing, paidBlocks: ["block-1"], limit: usedLimit),
            .skip(.alreadyPaid)
        )
        XCTAssertEqual(decide(track: track, pairing: pairing, limit: usedLimit), .skip(.overDailyLimit(remainingSats: 50)))

        XCTAssertEqual(
            decideManual(track: track, pairing: pairing),
            .pay(payload: payload, parts: [BoostPart(destination: payload.destinations[0], sats: 100)])
        )
    }

    func testManualRuleOrder() {
        // In each step, all subsequent rules also stop the boost. The first rule that stops it gives the result.
        XCTAssertEqual(decideManual(track: nil, pairing: BoostPairing()), .skip(.noTrack))
        XCTAssertEqual(decideManual(track: nil, pairing: feeOverPairing()), .skip(.noTrack))
        XCTAssertEqual(decideManual(track: otherTrack, pairing: feeOverPairing()), .skip(.noPayload))
    }
}

extension BoostPlanTests {
    // ADR 0047 §Overrides items 3, 6 and 8, §The limits and §The minimum play time.
    func testOnDemandDecisionOrderAndOverrideLimit() throws {
        let payload = try XCTUnwrap(pairing().payload(for: track))
        let target = BoostOverrideTarget.release(feedGuid: "feed-1")
        var songs = DailySongRecord()
        songs.insert("feed-1 item-1", on: day)
        func decision(
            enabled: Bool = true, amount: AutoBoostAmount = .amount(0), value: RelayValuePayload? = nil,
            blocks: Set<String> = ["block-1"], record: DailySongRecord? = songs,
            seconds: Double = 0, limit: SpendingLimit? = nil
        ) -> BoostDecision {
            BoostPlan.decideOnDemand(
                enabled: enabled, amount: amount, payload: value, paidBlocks: blocks,
                limit: limit ?? usedLimit, day: day,
                moment: PlayMoment(playId: UUID().uuidString, itemId: UUID().uuidString, playedSeconds: seconds, durationSeconds: 45.2),
                minimumPlaySeconds: 60, paidSongs: record
            )
        }
        XCTAssertEqual(decision(enabled: false, amount: .notPermitted), .skip(.disabled))
        XCTAssertEqual(decision(amount: .notPermitted), .skip(.outOfScope))
        XCTAssertEqual(decision(amount: .never(target)), .skip(.never(target)))
        XCTAssertEqual(decision(), .skip(.noPayload))
        XCTAssertEqual(decision(value: payload), .skip(.alreadyPaid))
        XCTAssertEqual(decision(value: payload, blocks: []), .skip(.songPaidToday))
        XCTAssertEqual(decision(value: payload, blocks: [], record: nil), .skip(.tooShort(minimumSeconds: 46)))
        XCTAssertEqual(decision(amount: .amount(200), value: payload, blocks: [], record: nil, seconds: 45.2),
                       .skip(.overDailyLimit(remainingSats: 50)))
        XCTAssertEqual(decision(value: payload, blocks: [], record: nil, seconds: 45.2, limit: SpendingLimit(daily: .noLimit, spentSats: 0, day: day)), .skip(.nothingToPay))
        let expected = BoostDecision.pay(payload: payload, parts: BoostSplit.parts(amountSats: 200, destinations: payload.destinations))
        XCTAssertEqual(decision(amount: .amount(200), value: payload, blocks: [], record: nil, seconds: 45.2, limit: openLimit), expected)
    }

    // ADR 0047 §The limits: the play record and the daily song record have different identities.
    func testOnDemandSecondPlayAndDailySongRecord() throws {
        let data = Data(#"{"feed_guid":"f","track_guid":"t","title":"Song","payment_routes":[{"route_type":"lnaddress","address":"a@merchant.io","split":100}]}"#.utf8)
        let track = try JSONDecoder().decode(TrackResponse.self, from: data)
        let destinations = (track.paymentRoutes ?? []).compactMap { route in
            payableDestination(route: RelayRoute(
                kind: route.routeType, address: route.address, name: route.recipientName,
                split: route.split, fee: route.fee == true,
                customKey: route.customKey, customValue: route.customValue
            ))
        }
        let first = try XCTUnwrap(onDemandPayload(play: RelayTrackPlay(
            title: track.title, feedGuid: track.feedGuid, itemGuid: track.trackGuid,
            feedTitle: track.feedTitle, playId: UUID().uuidString, destinations: destinations
        )))
        let second = try XCTUnwrap(onDemandPayload(play: RelayTrackPlay(
            title: track.title, feedGuid: track.feedGuid, itemGuid: track.trackGuid,
            feedTitle: track.feedTitle, playId: UUID().uuidString, destinations: destinations
        )))
        func decision(_ payload: RelayValuePayload, blocks: Set<String>, songs: DailySongRecord?, seconds: Double = 45,
                      duration: Double? = 45, minimum: Int = 60) -> BoostDecision {
            BoostPlan.decideOnDemand(enabled: true, amount: .amount(100), payload: payload, paidBlocks: blocks,
                                     limit: openLimit, day: day,
                                     moment: PlayMoment(playId: UUID().uuidString, itemId: UUID().uuidString, playedSeconds: seconds, durationSeconds: duration),
                                     minimumPlaySeconds: minimum, paidSongs: songs)
        }
        XCTAssertEqual(decision(first, blocks: [first.blockGuid], songs: nil), .skip(.alreadyPaid))
        var songs = DailySongRecord()
        songs.insert(try XCTUnwrap(DailySongRecord.songIdentity(of: first)), on: day)
        let restored = try JSONDecoder().decode(DailySongRecord.self, from: JSONEncoder().encode(songs))
        XCTAssertEqual(decision(second, blocks: [first.blockGuid], songs: restored), .skip(.songPaidToday))
        songs.insert("f t", on: "2026-10-05")
        guard case .pay = decision(second, blocks: [first.blockGuid], songs: songs) else { return XCTFail("Expected payment") }
        XCTAssertEqual(decision(second, blocks: [], songs: nil, duration: nil), .skip(.tooShort(minimumSeconds: 60)))
        guard case .pay = decision(second, blocks: [], songs: nil, seconds: 0, duration: nil, minimum: 0) else {
            return XCTFail("Expected payment")
        }
    }
}
