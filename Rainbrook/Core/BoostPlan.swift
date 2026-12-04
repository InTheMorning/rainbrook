import Foundation

/// The reason that the app does not pay a boost.
public enum BoostSkipReason: Equatable, Sendable {
    case disabled, outOfScope, noTrack, noPayload, alreadyPaid, songPaidToday
    /// ADR 0036 §The minimum play time: the track played for less than the setting.
    case tooShort(minimumSeconds: Int)
    case overDailyLimit(remainingSats: Int), nothingToPay
}

/// The decision for one completed track.
public enum BoostDecision: Equatable, Sendable {
    case pay(payload: LiveValuePayload, parts: [BoostPart])
    case skip(BoostSkipReason)
}

/// Decides if the app pays a boost for a completed track.
/// ADR 0036 §The pairing, §The split, §Manual boost and §The limits name the rules.
/// ADR 0036 §The minimum play time names the `tooShort` rule.
public enum BoostPlan {
    /// The decision. The rules apply in this sequence:
    /// disabled, outOfScope, noTrack, noPayload, alreadyPaid, songPaidToday, tooShort, overDailyLimit, nothingToPay.
    ///
    /// `playedSeconds` is the play time of the candidate. The `tooShort` rule applies when
    /// `minimumPlaySeconds` is more than 0 and `playedSeconds` is less than it.
    public static func decide(
        enabled: Bool, amountSats: Int, track: TrackDisplay?, pairing: BoostPairing,
        paidBlocks: Set<String>, limit: SpendingLimit, day: String,
        playedSeconds: Double, minimumPlaySeconds: Int, inScope: Bool = true, paidSongs: DailySongRecord? = nil
    ) -> BoostDecision {
        guard enabled else { return .skip(.disabled) }
        guard inScope else { return .skip(.outOfScope) }
        guard let track else { return .skip(.noTrack) }
        guard let payload = pairing.payload(for: track) else { return .skip(.noPayload) }
        guard !paidBlocks.contains(payload.blockGuid) else { return .skip(.alreadyPaid) }
        if let paidSongs, let identity = DailySongRecord.songIdentity(of: payload), paidSongs.contains(identity, on: day) {
            return .skip(.songPaidToday)
        }
        guard minimumPlaySeconds <= 0 || playedSeconds >= Double(minimumPlaySeconds) else {
            return .skip(.tooShort(minimumSeconds: minimumPlaySeconds))
        }
        // ADR 0039 item 7: with no limit, no plan gives overDailyLimit.
        if !limit.permits(amountSats, on: day), let remainingSats = limit.remaining(on: day) {
            return .skip(.overDailyLimit(remainingSats: remainingSats))
        }
        let parts = BoostSplit.parts(amountSats: amountSats, destinations: payload.destinations)
        guard !parts.isEmpty else { return .skip(.nothingToPay) }
        return .pay(payload: payload, parts: parts)
    }

    /// A manual boost: no enabled check, no paid block check and no daily limit check (ADR 0036 §The limits).
    /// The rules apply in this sequence: noTrack, noPayload, nothingToPay.
    public static func decideManual(amountSats: Int, track: TrackDisplay?, pairing: BoostPairing) -> BoostDecision {
        guard let track else { return .skip(.noTrack) }
        guard let payload = pairing.payload(for: track) else { return .skip(.noPayload) }
        let parts = BoostSplit.parts(amountSats: amountSats, destinations: payload.destinations)
        guard !parts.isEmpty else { return .skip(.nothingToPay) }
        return .pay(payload: payload, parts: parts)
    }
}
