import Foundation

/// The user texts for the boost result line in Settings.
/// ADR 0012 §The limits names the reasons. The task 005 packet gives the texts.
public enum BoostStatusText {
    /// The text after a boost.
    public static func text(for result: BoostResult) -> String {
        guard result.paidParts > 0 || result.unknownParts > 0 else {
            return "The boost failed. No payment was sent."
        }
        var sentences: [String] = []
        if result.paidParts > 0 {
            sentences.append("Boosted \(result.paidSats) sats.")
        }
        let failed = result.totalParts - result.paidParts - result.unknownParts
        if failed > 0 {
            sentences.append("\(failed) of \(result.totalParts) payments failed.")
        }
        if result.unknownParts > 0 {
            sentences.append("The result of \(result.unknownParts) payments is not known.")
        }
        return sentences.joined(separator: " ")
    }

    /// The text after a retry of a boost: "Retry: " and the text of the result. ADR 0036 §The retry.
    public static func retryText(for result: BoostResult) -> String {
        "Retry: " + text(for: result)
    }

    /// The text for a boost that did not occur. Gives nil when the reason needs no message.
    public static func text(for reason: BoostSkipReason) -> String? {
        switch reason {
        case .overDailyLimit(let remainingSats):
            return "No boost. Only \(remainingSats) sats of the daily limit remain."
        case .nothingToPay:
            return "No boost. The track has no recipient."
        case .tooShort(let seconds):
            return "No boost. The track played for less than \(seconds) seconds."
        case .never(let target):
            switch target {
            case .release: return "No boost. Auto-boost is off for this release."
            case .artistName, .artistPublisher: return "No boost. Auto-boost is off for this artist."
            case .station: return "No boost. Auto-boost is off for this station."
            }
        case .songPaidToday:
            return "No boost. This song got an auto-boost today."
        case .disabled, .outOfScope, .noTrack, .noPayload, .alreadyPaid:
            return nil
        }
    }

    /// The text when no wallet is connected.
    public static let noWallet = "No boost. Connect a wallet."
}
