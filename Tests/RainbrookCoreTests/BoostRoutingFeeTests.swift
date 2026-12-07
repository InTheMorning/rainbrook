import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class BoostRoutingFeeTests: XCTestCase {
    func testEstimateRoundsEachPartThenTotalToSats() {
        let destinations = (0..<7).map { destination($0) }
        XCTAssertEqual(BoostRoutingFee.estimateSats(parts: destinations.map { BoostPart(destination: $0, msat: 100_000) }), 7)
        XCTAssertEqual(BoostRoutingFee.estimateSats(parts: [BoostPart(destination: destinations[0], msat: 2_000_000_000)]), 3)
        XCTAssertEqual(BoostRoutingFee.estimateSats(parts: []), 0)
        XCTAssertEqual(BoostRoutingFee.estimateSats(parts: [BoostPart(destination: destinations[0], msat: 500)]), 1)
    }

    func testManualPreviewEstimatesOnlyPaidShares() {
        // musicindex ADR 0114 R-AMOUNT-7: each part that Rainbrook pays adds a routing fee estimate.
        let twoKeysend = ManualBoostPreview(amountSats: 100, destinations: [destination(0), destination(1)])
        XCTAssertEqual(twoKeysend.shares.count, 2, "musicindex ADR 0114 R-AMOUNT-7 has two recipient shares.")
        XCTAssertEqual(twoKeysend.routingFeeSats, 2, "musicindex ADR 0114 R-AMOUNT-7 estimates both keysend fees.")

        let destinations = [
            destination(0, split: 99.999),
            destination(1, split: 0.001, kind: .lightningAddress(name: "zero", host: "pay.io"))
        ]
        let preview = ManualBoostPreview(amountSats: 100, destinations: destinations)

        XCTAssertEqual(preview.shares.count, 2, "musicindex ADR 0114 R-AMOUNT-7 preserves both split rows.")
        XCTAssertEqual(preview.shares[1].msat, 0, "musicindex ADR 0114 R-AMOUNT-7 does not pay a zero share.")
        XCTAssertEqual(preview.routingFeeSats, 1, "musicindex ADR 0114 R-AMOUNT-7 excludes the zero share from fees.")
    }

    private func destination(
        _ index: Int, split: Double = 1,
        kind: RelayDestinationKind? = nil
    ) -> RelayValueDestination {
        let destinationKind = kind ?? .node(pubkey: "02" + String(repeating: String(index % 10), count: 64))
        return RelayValueDestination(
            kind: destinationKind, name: nil, split: split, fee: false, customKey: nil, customValue: nil
        )
    }
}
