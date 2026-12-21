import Foundation

/// ADR 0048 item 12: the rows of the Settings root and the Library row. musicindex ADR 0145 R-ABOUT-1 item 1 adds **About**.
public struct SettingsRootRow: Equatable, Sendable {
    public enum Kind: Equatable, Hashable, Sendable { case library, playback, wallet, boosts, savedFilter, node, diagnostics, about }
    public let kind: Kind
    public let title: String
    public let value: String?
}

public enum SettingsRoot {
    public static func rows(
        downloadWhatYouAdd: Bool, streamQuality: StreamQuality, walletConnected: Bool, autoBoostOn: Bool, savedFilterText: String,
        nodeHost: String
    ) -> [SettingsRootRow] {
        [
            .init(kind: .library, title: "Library", value: downloadWhatYouAdd ? "On" : "Off"),
            .init(kind: .playback, title: "Playback", value: streamQuality.label),
            .init(kind: .wallet, title: "Wallet", value: walletConnected ? "Connected" : "Not connected"),
            .init(kind: .boosts, title: "Boosts", value: autoBoostOn ? "Auto-boost on" : "Auto-boost off"),
            .init(kind: .savedFilter, title: "Saved filter", value: savedFilterValue(savedFilterText)),
            .init(kind: .node, title: "Node", value: nodeHost),
            .init(kind: .diagnostics, title: "Diagnostics", value: nil),
            .init(kind: .about, title: AboutScreen.title, value: nil)
        ]
    }

    /// ADR 0048 item 66: the saved text with no spaces at the ends, or "Off" when no text is saved.
    public static func savedFilterValue(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Off" : trimmed
    }
}
