import Foundation
import MusicIndexFFI

/// The boost sheet texts of ADR 0048 items 53, 55, 56 and 58.
public enum BoostSheetText {
    public static func sendButton(amountSats: Int) -> String {
        "Send \(CountText.sats(amountSats))"
    }

    public static func routingFeeEstimate(preview: ManualBoostPreview) -> String {
        let count = preview.shares.filter { $0.msat > 0 }.count
        let payments = CountText.count(count, "payment", "payments")
        return "Routing fees are extra: about \(CountText.sats(preview.routingFeeSats)) for \(payments)."
    }

    /// A station track names its album, or else its title. A queue track names its title.
    public static func paymentsFooter(target: ManualBoostTarget, amountSats: Int) -> String {
        let name = switch target {
        case .station(let track): track.album.flatMap { $0.isEmpty ? nil : $0 } ?? track.title
        case .onDemand(let title, _, _): title
        }
        return "The split of \(name) for \(CountText.sats(amountSats))."
    }

    public static func autoBoostSettingsValue(enabled: Bool, amountSats: Int) -> String {
        enabled ? "On, \(CountText.sats(amountSats))" : "Off"
    }

    public static func overrideTitle(for target: BoostOverrideTarget) -> String {
        switch target {
        case .release: "For this release"
        case .station: "For this station"
        }
    }

    public static func overrideValue(for choice: BoostOverrideChoice?) -> String {
        switch choice {
        case .amount(let amount): CountText.sats(amount)
        case .never: "Never"
        case nil: "Default"
        }
    }

    public static func autoBoostFooter() -> String {
        "The amount, the daily limit and the minimum play time are in Auto-boost settings."
    }

    public static func historyFooter() -> String {
        "The app keeps the last 200 boosts. A tap on a boost shows each payment."
    }
}
