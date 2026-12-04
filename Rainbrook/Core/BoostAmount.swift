import Foundation

/// The part of each recipient entry of one payment, in millisats (musicindex ADR 0114).
///
/// This is a port of `split_amount` of the crate `musicindex-value` (musicindex-lib `d58c134`). A Swift app cannot use
/// the crate. The case file `Tests/RainbrookCoreTests/Vectors/musicindex-lib/amounts.json` is a copy of the case file
/// of the crate with the same bytes (musicindex ADR 0114 R-VALUE-4 item 9). `BoostAmountTests` runs each case.
///
/// Each step uses the same IEEE 754 operations, in the same sequence, as the crate. Thus the two give the same parts.
/// Do not change the sequence of an operation.
public enum BoostAmount {
    /// One recipient entry of a value block.
    public struct Entry: Equatable, Sendable {
        /// The share of the entry. Nil is a share that is not valid.
        public var share: Double?
        /// True for `fee="true"`.
        public var fee: Bool

        public init(share: Double?, fee: Bool) {
            self.share = share
            self.fee = fee
        }
    }

    /// The value block of a song that a `podcast:valueTimeSplit` gives.
    public struct SongBlock: Equatable, Sendable {
        /// The `remotePercentage`, from 0 to 100. Nil is an attribute that the feed does not give, and it is 100.
        public var remotePercentage: Double?
        public var entries: [Entry]

        public init(remotePercentage: Double?, entries: [Entry]) {
            self.remotePercentage = remotePercentage
            self.entries = entries
        }
    }

    /// The data of one payment.
    public struct Payment: Equatable, Sendable {
        public var amountMsat: UInt64
        /// The percent of each app recipient (R-AMOUNT-2). The feed does not give these recipients.
        public var appPercents: [Double]
        /// The entries of the value block of the episode.
        public var episode: [Entry]
        public var songs: [SongBlock]

        public init(amountMsat: UInt64, appPercents: [Double], episode: [Entry], songs: [SongBlock]) {
            self.amountMsat = amountMsat
            self.appPercents = appPercents
            self.episode = episode
            self.songs = songs
        }
    }

    /// The part of each entry, in millisats. Each list has one item for each entry, in the same sequence. Two entries
    /// with the same address keep two parts (R-AMOUNT-5).
    public struct Parts: Equatable, Sendable {
        public var app: [UInt64]
        public var episode: [UInt64]
        public var songs: [[UInt64]]

        public init(app: [UInt64], episode: [UInt64], songs: [[UInt64]]) {
            self.app = app
            self.episode = episode
            self.songs = songs
        }
    }

    /// The cause of a payment that `split` cannot divide.
    public enum Failure: Error, Equatable, Sendable {
        /// An app percent is not finite or not from 0 to 100, or the app percents total more than 100.
        case appPercent
        /// A `remotePercentage` is not finite or not from 0 to 100, or the song blocks total more than 100.
        case remotePercentage
    }

    /// The part of each entry of `payment`, in millisats (musicindex ADR 0114 R-AMOUNT-1 to R-AMOUNT-5).
    ///
    /// 1. Each app recipient gets its percent of the full amount. The feed pool is the rest (R-AMOUNT-2).
    /// 2. Each fee entry of the episode gets its share of the feed pool (R-AMOUNT-3, R-AMOUNT-4 item 1).
    /// 3. Each song block gets its `remotePercentage` of the remainder. Each song entry, fee or not, gets its share of
    ///    the song part (R-AMOUNT-4 items 2 and 3).
    /// 4. The other episode entries divide the rest of the remainder by their shares.
    ///
    /// Each pool and each part is rounded down to a full millisat. The amount that the rounding removes is not sent
    /// (R-AMOUNT-1).
    public static func split(_ payment: Payment) throws(Failure) -> Parts {
        guard let appTotal = percentTotal(payment.appPercents) else { throw .appPercent }
        let remote = payment.songs.map { $0.remotePercentage ?? 100.0 }
        guard let remoteTotal = percentTotal(remote) else { throw .remotePercentage }

        let amount = payment.amountMsat
        let app = payment.appPercents.map { take(amount, $0, 100) }
        let feed = take(amount, 100 - appTotal, 100)

        let episodeFractions = fractions(payment.episode.map(\.share))
        let total = episodeFractions.lazy.compactMap { $0?.total }.first
        var feeTotal = 0.0
        for (entry, fraction) in zip(payment.episode, episodeFractions) where entry.fee {
            if let fraction { feeTotal += fraction.n }
        }
        // An episode block with no valid share total gives the full feed pool to the song blocks.
        let remainder = total.map { take(feed, $0 - feeTotal, $0) } ?? feed
        let rest = take(remainder, 100 - remoteTotal, 100)
        let episode = zip(payment.episode, episodeFractions).map { entry, fraction -> UInt64 in
            guard let fraction else { return 0 }
            if entry.fee { return take(feed, fraction.n, fraction.total) }
            return take(rest, fraction.n, fraction.total - feeTotal)
        }

        let songs = zip(payment.songs, remote).map { song, percent -> [UInt64] in
            let part = take(remainder, percent, 100)
            return fractions(song.entries.map(\.share)).map { fraction in
                fraction.map { take(part, $0.n, $0.total) } ?? 0
            }
        }
        return Parts(app: app, episode: episode, songs: songs)
    }

    /// A part rounded down to full sats, for a payment path with no millisats (musicindex ADR 0114 R-AMOUNT-1 item 3).
    /// A part below 1 sat gives 0, and the app sends no payment for it.
    public static func wholeSats(_ msat: UInt64) -> UInt64 {
        msat / 1000
    }

    /// The share in the text of a `split` attribute, with the rule of `parse_share` of the crate. Empty text gives nil.
    /// Text of only spaces gives 0. Other text gives its number, or nil when it is not a number.
    public static func parseShare(_ text: String) -> Double? {
        if text.isEmpty { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return 0 }
        return Double(trimmed)
    }

    /// The percentage of each share with the shares method (musicindex ADR 0075 R-VALUE-5). A block with one entry
    /// gives 100 to it.
    public static func percentages(_ shares: [Double?]) -> [Double?] {
        if shares.count == 1 { return [100] }
        return fractions(shares).map { fraction in fraction.map { $0.n / $0.total * 100 } }
    }

    /// The fraction n / S of each share (musicindex ADR 0075 R-VALUE-5 items 2 to 5). A block with one entry gives
    /// (1, 1). A share that is not valid gives nil. Each item is nil when S is 0.
    private static func fractions(_ shares: [Double?]) -> [(n: Double, total: Double)?] {
        if shares.count == 1 { return [(1, 1)] }
        var total = 0.0
        for share in shares {
            if let n = valid(share) { total += n }
        }
        return shares.map { share in
            guard let n = valid(share), total > 0 else { return nil }
            return (n, total)
        }
    }

    /// A valid share is finite and 0 or more (musicindex ADR 0075 R-VALUE-5 item 3).
    private static func valid(_ share: Double?) -> Double? {
        guard let share, share.isFinite, share >= 0 else { return nil }
        return share
    }

    /// The total of `percents`, or nil when a percent is not finite or not from 0 to 100, or the total is above 100.
    private static func percentTotal(_ percents: [Double]) -> Double? {
        let allValid = percents.allSatisfy { $0.isFinite && (0...100).contains($0) }
        var total = 0.0
        for percent in percents { total += percent }
        return allValid && total <= 100 ? total : nil
    }

    /// floor(pool × n / total), not more than `pool`. Multiply first, then divide, then floor, as `take` of the crate.
    /// Gives 0 when `total` or `n` is 0 or less.
    private static func take(_ pool: UInt64, _ n: Double, _ total: Double) -> UInt64 {
        guard total > 0, n > 0 else { return 0 }
        let part = (Double(pool) * n / total).rounded(.down)
        return part >= Double(pool) ? pool : UInt64(part)
    }
}
