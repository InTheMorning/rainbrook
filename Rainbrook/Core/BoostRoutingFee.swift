import Foundation
import MusicIndexFFI

/// Estimates the routing fees for the parts that Rainbrook pays (ADR 0047 §The routing fee item 2).
public enum BoostRoutingFee {
    /// For each part with more than 0 msat: 1,000 msat plus 1 millionth of the part, rounded down to a full msat, as
    /// LND calculates a fee with the defaults of 1 sat and 1 ppm. The total is rounded up to full sats.
    public static func estimateSats(parts: [BoostPart]) -> Int {
        let feeMsat = parts.reduce(Int64(0)) { total, part in
            guard part.msat > 0 else { return total }
            let ppm = part.msat / 1_000_000
            return total + 1_000 + ppm
        }
        return Int(feeMsat / 1_000 + (feeMsat % 1_000 == 0 ? 0 : 1))
    }
}

/// The state of the boost sheet for one amount, before Send (ADR 0047 §Manual boost).
public struct ManualBoostPreview: Equatable, Sendable {
    public let shares: [BoostShare]
    /// The estimate for the shares that Rainbrook pays. It is 0 when no share is paid.
    public let routingFeeSats: Int

    /// Builds the split and fee estimate for the amount and destinations (musicindex ADR 0114 R-AMOUNT-7).
    public init(amountSats: Int, destinations: [RelayValueDestination]) {
        let allShares = boostShares(amountSats: Int64(amountSats), destinations: destinations)
        shares = allShares
        routingFeeSats = BoostRoutingFee.estimateSats(
            parts: allShares.filter { $0.msat > 0 }.map {
                BoostPart(destination: $0.destination, msat: $0.msat)
            }
        )
    }

    public static let empty = ManualBoostPreview(shares: [], routingFeeSats: 0)

    private init(shares: [BoostShare], routingFeeSats: Int) {
        self.shares = shares
        self.routingFeeSats = routingFeeSats
    }
}
