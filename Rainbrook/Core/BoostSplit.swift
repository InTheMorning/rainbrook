import Foundation
import MusicIndexFFI

/// One part of a boost: the destination and the millisats that the app pays.
public struct BoostPart: Equatable, Sendable {
    public let destination: RelayValueDestination
    public let msat: Int64
    /// The full sats of the part, rounded down.
    public var sats: Int { Int(wholeSats(msat: UInt64(max(0, msat)))) }

    public init(destination: RelayValueDestination, msat: Int64) {
        self.destination = destination
        self.msat = msat
    }

    public init(destination: RelayValueDestination, sats: Int) {
        self.init(destination: destination, msat: Int64(sats) * 1000)
    }
}

/// One payable destination in the split that the boost sheet shows.
///
/// `percent` is the percentage of the entry with the shares method (musicindex ADR 0075 R-VALUE-5). `msat` is what
/// the app pays. It is 0 for a part that the app does not pay (ADR 0036 §The split item 4).
public struct BoostShare: Equatable, Sendable {
    public let destination: RelayValueDestination
    public let percent: Double
    public let msat: Int64
    /// The full sats of the share, rounded down.
    public var sats: Int { Int(wholeSats(msat: UInt64(max(0, msat)))) }

    public init(destination: RelayValueDestination, percent: Double, msat: Int64) {
        self.destination = destination
        self.percent = percent
        self.msat = msat
    }
}

/// Divides a boost amount among the payable destinations of a live payload. ADR 0036 §The split names the rules.
public enum BoostSplit {
    /// The parts of the boost, in destination order. It leaves out each part of 0 msat (ADR 0036 §The split item 4).
    public static func parts(amountSats: Int, destinations: [RelayValueDestination]) -> [BoostPart] {
        shares(amountSats: amountSats, destinations: destinations)
            .filter { $0.msat > 0 }
            .map { BoostPart(destination: $0.destination, msat: $0.msat) }
    }

    /// Each payable destination with its percentage and its paid millisats, in destination order.
    ///
    /// The destinations are the entries of one episode block, with no app recipient and no song block (ADR 0036
    /// §The split item 1). An amount of 0 or less, or an amount in millisats that is too large, gives no share.
    public static func shares(amountSats: Int, destinations: [RelayValueDestination]) -> [BoostShare] {
        guard amountSats > 0 else { return [] }
        let (amountMsat, overflow) = Int64(amountSats).multipliedReportingOverflow(by: 1000)
        guard !overflow else { return [] }

        // musicindex ADR 0117 R-CORE-8: musicindex-value gives the parts through the binding. The binding reads each
        // share from text. The Swift text of a Double reads back as the same Double, so no share changes.
        let shares = destinations.map { String($0.split) }
        let payment = ValuePayment(
            amountMsat: UInt64(amountMsat),
            appPercents: [],
            episode: shares.indices.map { ValueEntry(share: shares[$0], fee: destinations[$0].fee) },
            songs: []
        )
        // A payment with no app percent and no song block cannot give a ValueAmountError. The sheet shows no share.
        guard let divided = try? splitAmount(payment: payment) else { return [] }
        let percents = percentages(shares: shares)

        return destinations.indices.map { index in
            let destination = destinations[index]
            let msat = divided.episode[index]
            // ADR 0036 §The split items 2 and 3: a keysend part pays millisats. A lightning address part pays full sats.
            let paid: UInt64
            switch destination.kind {
            case .node: paid = msat
            case .lightningAddress: paid = wholeSats(msat: msat) * 1000
            }
            return BoostShare(destination: destination, percent: percents[index] ?? 0, msat: Int64(paid))
        }
    }
}
