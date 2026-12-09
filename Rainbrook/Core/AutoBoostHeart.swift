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
/// The mark keeps the play that was current when the result arrived. The end of the queue does not clear it.
public struct AutoBoostHeartMark: Equatable, Sendable {
    private var failed = false
    private var playID: UUID?

    public init() {}

    public mutating func record(failed: Bool, currentPlayID: UUID?) {
        self.failed = failed
        playID = currentPlayID
    }

    /// A play that is not the kept play clears the mark.
    public mutating func playStarted(_ id: UUID) {
        if id != playID { failed = false }
    }

    public var isShown: Bool { failed }

    public static func failed(_ result: BoostResult) -> Bool {
        (result.paidParts == 0 && result.unknownParts == 0)
            || result.totalParts > result.paidParts + result.unknownParts
    }
}
