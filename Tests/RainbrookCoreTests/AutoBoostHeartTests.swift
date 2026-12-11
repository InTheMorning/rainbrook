import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class AutoBoostHeartTests: XCTestCase {
    private func heart(
        enabled: Bool = true, amount: AutoBoostAmount = .amount(100), hasValue: Bool? = true,
        played: Double = 0, threshold: Double = 60, reduceMotion: Bool = false
    ) -> AutoBoostHeart {
        AutoBoostHeart.make(
            enabled: enabled, amount: amount, hasValue: hasValue, playedSeconds: played,
            thresholdSeconds: threshold, reduceMotion: reduceMotion
        )
    }

    func testFillFollowsPlayedAudioAndClampsAtBothEnds() {
        for (played, expected) in [(-10.0, 0.0), (0, 0), (30, 0.5), (60, 1), (90, 1)] {
            XCTAssertEqual(heart(played: played).fill, expected)
        }
        XCTAssertEqual(heart(threshold: 0).fill, 1)
        XCTAssertEqual(heart(threshold: -1).fill, 1)
        XCTAssertEqual(AutoBoostHeart.none.fill, 0)
        XCTAssertNil(AutoBoostHeart.none.amount)
        XCTAssertNil(AutoBoostHeart.none.accessibilityValue)
    }

    func testDefaultAndReleaseOverrideAmounts() {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let overrides = BoostOverrides(defaults: defaults)
        let release = BoostOverrideTarget.release(feedGuid: "feed")
        func amount() -> AutoBoostAmount {
            overrides.amount(permitted: true, release: release, station: nil, defaultAmount: 100)
        }
        XCTAssertEqual(heart(amount: amount()).amount, 100)
        XCTAssertTrue(overrides.set(.amount(250), for: release, name: "Release"))
        XCTAssertEqual(heart(amount: amount()).amount, 250)
        XCTAssertEqual(heart(amount: amount()).accessibilityValue,
                       "Auto-boost sends 250 sats when this song ends, after 60 more seconds.")
    }

    func testVoiceOverBeforeAndAfterThreshold() {
        XCTAssertEqual(heart(played: 24).accessibilityValue,
                       "Auto-boost sends 100 sats when this song ends, after 36 more seconds.")
        XCTAssertEqual(heart(played: 58.1).accessibilityValue,
                       "Auto-boost sends 100 sats when this song ends, after 2 more seconds.")
        XCTAssertEqual(heart(played: 59.1).accessibilityValue,
                       "Auto-boost sends 100 sats when this song ends, after 1 more second.")
        for played in [60.0, 90] {
            XCTAssertEqual(heart(played: played).accessibilityValue,
                           "Auto-boost sends 100 sats when this song ends.")
        }
        XCTAssertEqual(heart(threshold: 0).accessibilityValue,
                       "Auto-boost sends 100 sats when this song ends.")
    }

    func testUnavailableAutoBoostHasNoFillOrAmountAndUsesExistingReason() {
        let cases: [(Bool, AutoBoostAmount, Bool?)] = [
            (false, .amount(100), true),
            (false, .notPermitted, nil),
            (true, .never(.release(feedGuid: "feed")), true),
            (true, .never(.station(id: UUID())), true),
            (true, .notPermitted, true),
            (true, .amount(100), nil),
            (true, .amount(100), false)
        ]
        for (enabled, amount, hasValue) in cases {
            let value = heart(enabled: enabled, amount: amount, hasValue: hasValue, played: 90)
            XCTAssertEqual(value.fill, 0)
            XCTAssertNil(value.amount)
            XCTAssertEqual(value.accessibilityValue, AutoBoostLine.before(
                enabled: enabled, amount: amount, hasValue: hasValue, playedSeconds: 90, thresholdSeconds: 60
            ))
        }
        XCTAssertEqual(heart(enabled: false).accessibilityValue, "Auto-boost is off")
        XCTAssertEqual(heart(amount: .never(.release(feedGuid: "feed"))).accessibilityValue,
                       "Auto-boost is off for this release")
    }

    func testReduceMotionRoundsDownToQuartersWithoutChangingVoiceOver() {
        for (fraction, expected) in [(0.2, 0.0), (0.3, 0.25), (0.5, 0.5), (0.99, 0.75), (1, 1), (1.5, 1)] {
            let reduced = heart(played: fraction * 100, threshold: 100, reduceMotion: true)
            XCTAssertEqual(reduced.fill, expected)
            XCTAssertEqual(reduced.amount, 100)
            XCTAssertEqual(reduced.accessibilityValue, heart(played: fraction * 100, threshold: 100).accessibilityValue)
        }
    }

    func testMarkStaysUntilNextPlayOrNextResult() {
        let boosted = UUID(), next = UUID(), later = UUID()
        var mark = AutoBoostHeartMark()
        XCTAssertFalse(mark.isShown)
        // The result comes after the next play started.
        mark.record(failed: true, boostedPlayID: boosted, currentPlayID: next)
        XCTAssertTrue(mark.isShown)
        mark.playStarted(next)
        XCTAssertTrue(mark.isShown)
        mark.playStarted(later)
        XCTAssertFalse(mark.isShown)
    }

    func testMarkOfResultBeforeNextPlayShowsOnNextPlay() {
        let boosted = UUID(), next = UUID(), later = UUID()
        var mark = AutoBoostHeartMark()
        // The result comes while the boosted play is still selected, for example with no wallet.
        mark.record(failed: true, boostedPlayID: boosted, currentPlayID: boosted)
        XCTAssertTrue(mark.isShown)
        mark.playStarted(boosted)
        XCTAssertTrue(mark.isShown)
        // The next play keeps the mark, also for each new tick of its play time.
        mark.playStarted(next)
        mark.playStarted(next)
        XCTAssertTrue(mark.isShown)
        mark.playStarted(later)
        XCTAssertFalse(mark.isShown)
    }

    func testMarkStaysAtQueueEndAndNextResultChangesIt() {
        let boosted = UUID(), next = UUID()
        var mark = AutoBoostHeartMark()
        // The last track of the queue: no play is current when the result comes.
        mark.record(failed: true, boostedPlayID: boosted, currentPlayID: nil)
        XCTAssertTrue(mark.isShown)
        mark.playStarted(next)
        XCTAssertTrue(mark.isShown)
        // A later result that did not fail clears the mark, for example a retry.
        mark.record(failed: false, boostedPlayID: nil, currentPlayID: next)
        XCTAssertFalse(mark.isShown)
        // A failed retry marks the current play.
        mark.record(failed: true, boostedPlayID: nil, currentPlayID: next)
        XCTAssertTrue(mark.isShown)
        mark.playStarted(UUID())
        XCTAssertFalse(mark.isShown)
    }

    func testMarkClassifiesFailedPaidUnknownAndMixedParts() {
        func result(_ outcomes: [BoostPaymentResult]) -> BoostResult {
            BoostResult(parts: outcomes.map {
                BoostPartResult(name: "Recipient", kind: .keysend, sats: 50, result: $0)
            })
        }
        XCTAssertTrue(AutoBoostHeartMark.failed(result([])))
        XCTAssertTrue(AutoBoostHeartMark.failed(result([.failed])))
        XCTAssertTrue(AutoBoostHeartMark.failed(result([.confirmed, .failed])))
        XCTAssertTrue(AutoBoostHeartMark.failed(result([.unknown, .failed])))
        XCTAssertFalse(AutoBoostHeartMark.failed(result([.confirmed, .confirmed])))
        XCTAssertFalse(AutoBoostHeartMark.failed(result([.unknown])))
        XCTAssertFalse(AutoBoostHeartMark.failed(result([.confirmed, .unknown])))
    }

    func testFullHeartWaitsForBoostMomentAndNextPlayStartsEmpty() throws {
        let itemID = UUID().uuidString
        let plays = OnDemandPlays()
        XCTAssertEqual(plays.update(event: .start(itemId: itemID, playId: UUID().uuidString, durationSeconds: 90, position: 0)), .none)
        for second in 1...60 { _ = plays.update(event: .played(position: Double(second))) }
        let full = try XCTUnwrap(plays.view().current)
        XCTAssertEqual(heart(played: full.playedSeconds).fill, 1)
        XCTAssertFalse(full.boosted)
        for second in 61...89 { _ = plays.update(event: .played(position: Double(second))) }
        XCTAssertEqual(heart(played: try XCTUnwrap(plays.view().current).playedSeconds).fill, 1)
        guard case .left(let moment) = plays.update(event: .leave(ended: true)) else {
            return XCTFail("Expected the completed play.")
        }
        XCTAssertEqual(moment.playId, full.playId)
        XCTAssertEqual(moment.playedSeconds, 90)
        let destination = try XCTUnwrap(payableDestination(route: RelayRoute(
            kind: "lnaddress", address: "artist@merchant.io", name: nil,
            split: 100, fee: false, customKey: nil, customValue: nil
        )))
        let payload = try XCTUnwrap(onDemandPayload(play: RelayTrackPlay(
            title: "Song", feedGuid: "feed", itemGuid: "track", feedTitle: nil, playId: moment.playId,
            destinations: [destination]
        )))
        let decision = BoostPlan.decideOnDemand(
            enabled: true, amount: .amount(100), payload: payload, paidBlocks: [],
            limit: SpendingLimit(daily: .noLimit, spentSats: 0, day: "2026-12-09"), day: "2026-12-09",
            moment: moment, minimumPlaySeconds: 60, paidSongs: nil
        )
        XCTAssertEqual(decision, .pay(payload: payload, parts: BoostSplit.parts(amountSats: 100, destinations: [destination])))
        XCTAssertNil(plays.view().current)
        XCTAssertEqual(plays.update(event: .leave(ended: true)), .none)
        XCTAssertEqual(plays.update(event: .start(itemId: itemID, playId: UUID().uuidString, durationSeconds: 90, position: 0)), .none)
        let next = try XCTUnwrap(plays.view().current)
        XCTAssertNotEqual(next.playId, full.playId)
        XCTAssertEqual(heart(played: next.playedSeconds).fill, 0)
        XCTAssertEqual(heart(played: full.playedSeconds).fill, 1)
    }
}
