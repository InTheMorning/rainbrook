import Foundation

/// ADR 0047 §The signals: the fill, amount and VoiceOver value of an on-demand play.
public struct AutoBoostHeart: Equatable, Sendable {
    public let fill: Double
    public let amount: Int?
    public let accessibilityValue: String?

    public static let none = AutoBoostHeart(fill: 0, amount: nil, accessibilityValue: nil)

    public static func make(
        enabled: Bool, amount: AutoBoostAmount, hasValue: Bool?, playedSeconds: Double,
        thresholdSeconds: Double, reduceMotion: Bool
    ) -> AutoBoostHeart {
        guard enabled, case .amount(let sats) = amount, hasValue == true else {
            return AutoBoostHeart(
                fill: 0, amount: nil,
                accessibilityValue: AutoBoostLine.before(
                    enabled: enabled, amount: amount, hasValue: hasValue,
                    playedSeconds: playedSeconds, thresholdSeconds: thresholdSeconds
                )
            )
        }
        let fraction = thresholdSeconds <= 0 ? 1 : min(1, max(0, playedSeconds / thresholdSeconds))
        let fill = reduceMotion ? (fraction * 4).rounded(.down) / 4 : fraction
        let text = "Auto-boost sends \(sats) sats when this song ends"
        let remaining = (thresholdSeconds - playedSeconds).rounded(.up)
        if playedSeconds < thresholdSeconds, remaining.isFinite, remaining > 0, remaining < Double(Int.max) {
            let seconds = Int(remaining)
            let unit = seconds == 1 ? "second" : "seconds"
            return AutoBoostHeart(
                fill: fill, amount: sats,
                accessibilityValue: text + ", after \(seconds) more \(unit)."
            )
        }
        return AutoBoostHeart(fill: fill, amount: sats, accessibilityValue: text + ".")
    }
}

/// ADR 0047 §The signals item 5: the mark of a failed result stays until the next play starts or the next result.
///
/// The result of a play comes at its boost moment, which is also the start of the next play. The result can come
/// before or after that start. So the mark belongs to the first play after the boosted play, and the play after
/// that one clears it. The end of the queue does not clear the mark.
public struct AutoBoostHeartMark: Equatable, Sendable {
    private var failed = false
    /// The play that got the auto-boost. Its own play time does not change the mark.
    private var boostedPlayID: UUID?
    /// The play that shows the mark, or nil until the first play after the boosted play starts.
    private var playID: UUID?

    public init() {}

    /// Records a result. `boostedPlayID` is the play that got the auto-boost, or nil for a retry.
    public mutating func record(failed: Bool, boostedPlayID: UUID?, currentPlayID: UUID?) {
        self.failed = failed
        self.boostedPlayID = boostedPlayID
        playID = currentPlayID == boostedPlayID ? nil : currentPlayID
    }

    /// The selected play. The first play after the boosted play keeps the mark. A different play clears it.
    public mutating func playStarted(_ id: UUID) {
        guard id != boostedPlayID else { return }
        if let playID {
            if id != playID { failed = false }
        } else {
            playID = id
        }
    }

    public var isShown: Bool { failed }

    public static func failed(_ result: BoostResult) -> Bool {
        (result.paidParts == 0 && result.unknownParts == 0)
            || result.totalParts > result.paidParts + result.unknownParts
    }
}
