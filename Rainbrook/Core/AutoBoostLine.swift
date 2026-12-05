import Foundation

/// ADR 0036 §The signals items 1 to 4.
public enum AutoBoostLine {
    public static func before(
        enabled: Bool, amount: AutoBoostAmount, hasValue: Bool?, playedSeconds: Double, thresholdSeconds: Double
    ) -> String? {
        guard enabled else { return "Auto-boost is off" }
        let sats: Int
        switch amount {
        case .notPermitted: return nil
        case .never(let target):
            switch target {
            case .release: return "Auto-boost is off for this release"
            case .artistName, .artistPublisher: return "Auto-boost is off for this artist"
            case .station: return "Auto-boost is off for this station"
            }
        case .amount(let value): sats = value
        }
        guard let hasValue else { return nil }
        guard hasValue else { return "No auto-boost. This track has no recipient." }
        let text = "\(sats) sats when this song ends"
        if playedSeconds < thresholdSeconds {
            let seconds = (thresholdSeconds - playedSeconds).rounded(.up)
            if seconds.isFinite, seconds >= 0, seconds < Double(Int.max) {
                let remaining = Int(seconds)
                let secondsText = String(remaining % 60)
                return text + ", after \(remaining / 60):" + (secondsText.count == 1 ? "0" : "") + secondsText + " more"
            }
        }
        return text
    }

    public static func after(title: String, amountSats: Int, recipients: [String], result: BoostResult) -> String {
        let names = recipients.isEmpty ? "" : " to " + recipients.joined(separator: ", ")
        return "\(title), \(amountSats) sats\(names). " + BoostStatusText.text(for: result)
    }
}
