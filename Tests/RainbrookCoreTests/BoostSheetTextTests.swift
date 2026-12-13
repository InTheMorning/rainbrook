import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class BoostSheetTextTests: XCTestCase {
    private func destination(_ split: Double) -> RelayValueDestination {
        RelayValueDestination(
            kind: .lightningAddress(name: "alice", host: "wallet.host"), name: nil, split: split,
            fee: false, customKey: nil, customValue: nil
        )
    }

    func testSendButtonUsesTheFieldAmount() {
        XCTAssertEqual(BoostSheetText.sendButton(amountSats: 42), "Send 42 sats")
        XCTAssertEqual(BoostSheetText.sendButton(amountSats: 100_000), "Send 100000 sats")
        XCTAssertEqual(BoostSheetText.sendButton(amountSats: 1), "Send 1 sat")
    }

    func testEstimateCountsOnlyPaidShares() {
        let one = ManualBoostPreview(amountSats: 1, destinations: [destination(100), destination(0)])
        XCTAssertEqual(BoostSheetText.routingFeeEstimate(preview: one), "Routing fees are extra: about 1 sat for 1 payment.")
        let two = ManualBoostPreview(amountSats: 10, destinations: [destination(1), destination(1)])
        XCTAssertEqual(BoostSheetText.routingFeeEstimate(preview: two), "Routing fees are extra: about 2 sats for 2 payments.")
        let rounded = ManualBoostPreview(amountSats: 1, destinations: [destination(1), destination(1)])
        XCTAssertEqual(BoostSheetText.routingFeeEstimate(preview: rounded), "Routing fees are extra: about 0 sats for 0 payments.")
        XCTAssertEqual(BoostSheetText.routingFeeEstimate(preview: .empty), "Routing fees are extra: about 0 sats for 0 payments.")
    }

    func testPaymentsFooterUsesAlbumOrTitle() {
        for album in [nil, "", "Release"] as [String?] {
            let track = RelayTrackDisplay.fixture(artist: "Artist", title: "Track", artwork: nil, album: album)
            let name = album == "Release" ? "Release" : "Track"
            XCTAssertEqual(BoostSheetText.paymentsFooter(target: .station(track: track), amountSats: 42), "The split of \(name) for 42 sats.")
            XCTAssertEqual(BoostSheetText.paymentsFooter(target: .station(track: track), amountSats: 1), "The split of \(name) for 1 sat.")
        }
    }

    func testAutoBoostSettingsValue() {
        XCTAssertEqual(BoostSheetText.autoBoostSettingsValue(enabled: true, amountSats: 42), "On, 42 sats")
        XCTAssertEqual(BoostSheetText.autoBoostSettingsValue(enabled: true, amountSats: 1), "On, 1 sat")
        XCTAssertEqual(BoostSheetText.autoBoostSettingsValue(enabled: false, amountSats: 42), "Off")
    }

    func testOverrideTitlesAndValues() {
        XCTAssertEqual(BoostSheetText.overrideTitle(for: .release(feedGuid: "release")), "For this release")
        XCTAssertEqual(BoostSheetText.overrideTitle(for: .station(id: UUID().uuidString)), "For this station")
        XCTAssertEqual(BoostSheetText.overrideValue(for: .amount(sats: 42)), "42 sats")
        XCTAssertEqual(BoostSheetText.overrideValue(for: .amount(sats: 1)), "1 sat")
        XCTAssertEqual(BoostSheetText.overrideValue(for: .never), "Never")
        XCTAssertEqual(BoostSheetText.overrideValue(for: nil), "Default")
    }

    func testFootersMatchTheDecisionRecord() {
        XCTAssertEqual(
            BoostSheetText.autoBoostFooter(),
            "The amount, the daily limit and the minimum play time are in Auto-boost settings."
        )
        XCTAssertEqual(
            BoostSheetText.historyFooter(),
            "The app keeps the last 200 boosts. A tap on a boost shows each payment."
        )
    }
}
