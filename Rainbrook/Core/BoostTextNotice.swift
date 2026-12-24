import Foundation

/// musicindex ADR 0145 R-ABOUT-5 item 1: the fields of the group **Each boost** on the Boosts screen.
public enum EachBoostField: CaseIterable, Sendable {
    case amount, message, from

    public var title: String {
        switch self {
        case .amount: appText("Boost amount")
        case .message: appText("Boost message")
        // Orchestrator choice of 2026-12-16: the title and the prompt give the same word, as on Android.
        case .from: appText("Your name")
        }
    }
}

/// musicindex ADR 0145 R-ABOUT-5: the words that tell the listener who receives the boost texts.
public enum BoostTextNotice {
    /// Item P4: the footer of the group **Each boost**. Operator decision of 2026-12-16: "your name", because the
    /// field shows "Your name".
    public static let eachBoostFooter =
        appText("The artists and podcasters that receive a boost also receive the boost message and your name.")
    /// Item P5: the line below **Message** in the send group of the boost sheet.
    public static let sendMessageFooter = appText("The artists and podcasters that receive this boost also receive the message.")
}
