import Foundation
import MusicIndexFFI

/// ADR 0058 item 12: the rows of the Settings root and the Library row. musicindex ADR 0145 R-ABOUT-1 item 1 adds **About**.
public struct SettingsRootRow: Equatable, Sendable {
    public enum Kind: Equatable, Hashable, Sendable { case library, playback, savedFilter, explicitContent, notifications, wallet, boosts, node, diagnostics, about }
    public let kind: Kind
    public let title: String
    public let value: String?

    public var accessibilityID: String {
        switch kind {
        case .library: "settingsRow-Library"
        case .playback: "settingsRow-Playback"
        case .savedFilter: "settingsRow-Saved filter"
        case .explicitContent: "settingsRow-Show explicit content"
        case .notifications: "settingsRow-Notifications"
        case .wallet: "settingsRow-Wallet"
        case .boosts: "settingsRow-Boosts"
        case .node: "settingsRow-Node"
        case .diagnostics: "settingsRow-Diagnostics"
        case .about: "settingsRow-About"
        }
    }

    /// The SF Symbol of the icon tile. It has no circle, because the tile is its shape.
    public var symbol: String {
        switch kind {
        case .library: "books.vertical"
        case .playback: "play"
        case .savedFilter: "line.3.horizontal.decrease"
        case .explicitContent: "eye"
        case .notifications: "bell"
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
        case .explicitContent: .init(dark: "#BF5AF2", light: "#AF52DE")
        case .wallet: .init(dark: "#248A3D", light: "#248A3D")
        case .boosts: .init(dark: "#B98000", light: "#B98000")
        case .notifications, .node: ColorTokens.accent
        case .diagnostics, .about: .init(dark: "#636366", light: "#636366")
        }
    }
}

public enum SettingsRoot {
    /// The groups of the list, from top to bottom.
    public static func groups(
        downloadSettings: DownloadSettings, streamQuality: StreamQuality, walletConnected: Bool, autoBoostOn: Bool, savedFilterText: String,
        nodeHost: String
    ) -> [[SettingsRootRow]] {
        [
            [
                .init(kind: .library, title: appText("Library"), value: downloadSettingsView(settings: downloadSettings, language: appLanguage).libraryValue),
                .init(kind: .playback, title: appText("Playback"), value: streamQuality.label),
                .init(kind: .savedFilter, title: appText("Saved filter"), value: savedFilterValue(savedFilterText)),
                .init(kind: .explicitContent, title: appText("Show explicit content"), value: nil)
            ],
            [.init(kind: .notifications, title: appText("Notifications"), value: nil)],
            [
                .init(kind: .wallet, title: appText("Wallet"), value: walletConnected ? appText("Connected") : appText("Not connected")),
                .init(kind: .boosts, title: appText("Boosts"), value: autoBoostOn ? appText("Auto-boost on") : appText("Auto-boost off"))
            ],
            [
                .init(kind: .node, title: appText("Node"), value: nodeHost),
                .init(kind: .diagnostics, title: appText("Diagnostics"), value: nil)
            ],
            [.init(kind: .about, title: AboutScreen.title, value: nil)]
        ]
    }

    /// ADR 0058 item 66: the saved text with no spaces at the ends, or "Off" when no text is saved.
    public static func savedFilterValue(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? appText("Off") : trimmed
    }
}
