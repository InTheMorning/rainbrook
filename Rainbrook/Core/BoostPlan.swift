import Foundation
import MusicIndexFFI

/// The reason that the app does not pay a boost.
public enum BoostSkipReason: Equatable, Sendable {
    case disabled, outOfScope, noTrack, noPayload, alreadyPaid, songPaidToday
    /// ADR 0036 §Overrides item 6: the override of the target is **Never auto-boost**.
    case never(BoostOverrideTarget)
    /// ADR 0036 §The minimum play time: the track played for less than the setting.
    case tooShort(minimumSeconds: Int)
    case overDailyLimit(remainingSats: Int), nothingToPay
}

/// The decision for one completed track.
public enum BoostDecision: Equatable, Sendable {
    case pay(payload: RelayValuePayload, parts: [BoostPart])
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
        enabled: Bool, amountSats: Int, track: RelayTrackDisplay?, pairing: BoostPairing,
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
        return automaticPayment(amountSats: amountSats, payload: payload, limit: limit, day: day)
    }

    /// ADR 0036 §Auto-boost of an on-demand item items 6 and 7, §Overrides and §The limits.
    public static func decideOnDemand(
        enabled: Bool, amount: AutoBoostAmount, payload: RelayValuePayload?, paidBlocks: Set<String>,
        limit: SpendingLimit, day: String, moment: OnDemandPlays.Moment, minimumPlaySeconds: Int,
        paidSongs: DailySongRecord?
    ) -> BoostDecision {
        guard enabled else { return .skip(.disabled) }
        let amountSats: Int
        switch amount {
        case .notPermitted: return .skip(.outOfScope)
        case .never(let target): return .skip(.never(target))
        case .amount(let value): amountSats = value
        }
        guard let payload else { return .skip(.noPayload) }
        guard !paidBlocks.contains(payload.blockGuid) else { return .skip(.alreadyPaid) }
        if let paidSongs, let identity = DailySongRecord.songIdentity(of: payload), paidSongs.contains(identity, on: day) {
            return .skip(.songPaidToday)
        }
        let audio = PlayedAudio(itemID: moment.itemID, durationSeconds: moment.durationSeconds)
        let threshold = audio.thresholdSeconds(minimumPlaySeconds: minimumPlaySeconds)
        guard moment.playedSeconds >= threshold else {
            return .skip(.tooShort(minimumSeconds: Int(threshold.rounded(.up))))
        }
        return automaticPayment(amountSats: amountSats, payload: payload, limit: limit, day: day)
    }

    private static func automaticPayment(
        amountSats: Int, payload: RelayValuePayload, limit: SpendingLimit, day: String
    ) -> BoostDecision {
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
    /// A station target pays the payload that the pairing gives for its track now. An on-demand target pays the value
    /// of its play (ADR 0036 §Manual boost).
    public static func decideManual(amountSats: Int, target: ManualBoostTarget?, pairing: BoostPairing) -> BoostDecision {
        let payload: RelayValuePayload?
        switch target {
        case nil: return .skip(.noTrack)
        case .station(let track): payload = pairing.payload(for: track)
        case .onDemand(_, _, let value): payload = value.isPayable ? value : nil
        }
        guard let payload else { return .skip(.noPayload) }
        let parts = BoostSplit.parts(amountSats: amountSats, destinations: payload.destinations)
        guard !parts.isEmpty else { return .skip(.nothingToPay) }
        return .pay(payload: payload, parts: parts)
    }
}
