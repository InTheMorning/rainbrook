import Foundation

/// The sections of the Boosts screen in their sequence, below the wallet rows (ADR 0058 items 27 and 28).
public enum BoostsScreenSection: CaseIterable, Sendable {
    case senderName, autoBoost, eachBoost, lastBoost, history
}

/// musicindex ADR 0145 R-ABOUT-5 item 1: the fields of the group **Each boost** on the Boosts screen.
public enum EachBoostField: CaseIterable, Sendable {
    case amount, message

    public var title: String {
        switch self {
        case .amount: appText("Boost amount")
        case .message: appText("Boost message")
        }
    }
}

/// musicindex ADR 0145 R-ABOUT-5: the words that tell the listener who receives the boost texts.
public enum BoostTextNotice {
    /// Item P4: the footer of the group **Each boost**. Operator decision of 2026-12-16: "your name", because the
    /// field shows "Your name".
    public static let eachBoostFooter =
        appText("The artists and podcasters that receive a boost also receive the boost message and your name.")
    /// Item P5: the line below **Message** and **Your name** in the send group of the boost sheet.
    public static let sendFooter =
        appText("The artists and podcasters that receive this boost also receive the message and your name.")
    /// The label of the name field on the Boosts screen and in the boost sheet.
    public static let senderNameLabel = appText("Your name")
    /// Item P7: the footer of the name section on the Boosts screen.
    public static let senderNameFooter =
        appText("Each boost sends this name, automatic or manual. You can change it for one boost before you send it.")
    /// Item P8: the prompt of the empty name row in the boost sheet.
    public static let noSenderNamePrompt = appText("No name: add one for this boost")
}
