import Foundation

/// ADR 0058 item 12: the rows of the Settings root and the Library row. musicindex ADR 0145 R-ABOUT-1 item 1 adds **About**.
public struct SettingsRootRow: Equatable, Sendable {
    public enum Kind: Equatable, Hashable, Sendable { case library, playback, savedFilter, wallet, boosts, node, diagnostics, about }
    public let kind: Kind
    public let title: String
    public let value: String?

    /// The SF Symbol of the icon tile. It is a plain glyph (musicindex ADR 0154 R-GLYPH-1).
    public var symbol: String {
        switch kind {
        case .library: "books.vertical"
        case .playback: "play"
        case .savedFilter: "line.3.horizontal.decrease"
        case .wallet: "creditcard"
        case .boosts: "bolt"
        case .node: "globe"
        case .diagnostics: "stethoscope"
        case .about: "info"
        }
    }

    /// The fill of the icon tile below the white glyph. The system orange, green, yellow and gray do not all have 3:1
    /// with white, so orange, green and gray are the slide colors of musicindex ADR 0154 R-SLIDEICON-1 item 4.
    public var tile: ColorTokens.Pair {
        switch kind {
        case .library: .init(dark: "#C45F00", light: "#C45F00")
        case .playback: .init(dark: "#FF375F", light: "#FF2D55") // The system pink.
        case .savedFilter: .init(dark: "#5E5CE6", light: "#5856D6") // The system indigo.
        case .wallet: .init(dark: "#248A3D", light: "#248A3D")
        case .boosts: .init(dark: "#B98000", light: "#B98000")
        case .node: ColorTokens.accent
        case .diagnostics, .about: .init(dark: "#636366", light: "#636366")
        }
    }
}

public enum SettingsRoot {
    /// The groups of the list, from top to bottom.
    public static func groups(
        downloadWhatYouAdd: Bool, streamQuality: StreamQuality, walletConnected: Bool, autoBoostOn: Bool, savedFilterText: String,
        nodeHost: String
    ) -> [[SettingsRootRow]] {
        [
            [
                .init(kind: .library, title: "Library", value: downloadWhatYouAdd ? "Auto-download on" : "Auto-download off"),
                .init(kind: .playback, title: "Playback", value: streamQuality.label),
                .init(kind: .savedFilter, title: "Saved filter", value: savedFilterValue(savedFilterText))
            ],
            [
                .init(kind: .wallet, title: "Wallet", value: walletConnected ? "Connected" : "Not connected"),
                .init(kind: .boosts, title: "Boosts", value: autoBoostOn ? "Auto-boost on" : "Auto-boost off")
            ],
            [
                .init(kind: .node, title: "Node", value: nodeHost),
                .init(kind: .diagnostics, title: "Diagnostics", value: nil)
            ],
            [.init(kind: .about, title: AboutScreen.title, value: nil)]
        ]
    }

    /// ADR 0058 item 66: the saved text with no spaces at the ends, or "Off" when no text is saved.
    public static func savedFilterValue(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Off" : trimmed
    }
}
