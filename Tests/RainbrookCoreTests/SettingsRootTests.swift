import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class SettingsRootTests: XCTestCase {
    func testRowOrderAndAllSummaryValues() {
        for (music, podcasts, summary) in [
            (false, false, "Auto-download off"), (true, false, "Auto-download: Music"),
            (false, true, "Auto-download: Podcasts"), (true, true, "Auto-download on")
        ] {
            var settings = defaultDownloadSettings()
            settings.music.autoDownload = music
            settings.podcasts.autoDownload = podcasts
            for quality in StreamQuality.allCases {
                for connected in [false, true] {
                    for enabled in [false, true] {
                        let groups = SettingsRoot.groups(
                            downloadSettings: settings, streamQuality: quality, walletConnected: connected, autoBoostOn: enabled,
                            savedFilterText: "-host:wavlake.com", nodeHost: "node.example"
                        )
                        XCTAssertEqual(groups.map { $0.map(\.kind) }, [
                            [.library, .playback, .savedFilter, .explicitContent], [.notifications], [.wallet, .boosts], [.node, .diagnostics], [.about]
                        ])
                        let rows = groups.flatMap { $0 }
                        XCTAssertEqual(rows.map(\.title), ["Library", "Playback", "Saved filter", "Show explicit content", "Notifications", "Wallet", "Boosts", "Node", "Diagnostics",
                                                         "About"])
                        XCTAssertEqual(rows.map(\.value), [
                            summary, quality.label, "-host:wavlake.com", nil, nil,
                            connected ? "Connected" : "Not connected", enabled ? "Auto-boost on" : "Auto-boost off",
                            "node.example", nil, nil
                        ])
                    }
                }
            }
        }
    }

    /// ADR 0058 item 12: the tile of each row.
    func testTilesHaveAPlainGlyphAndThreeToOneWithWhite() throws {
        let rows = SettingsRoot.groups(downloadSettings: defaultDownloadSettings(), streamQuality: .high, walletConnected: false,
                                       autoBoostOn: false, savedFilterText: "", nodeHost: "node.example").flatMap { $0 }
        XCTAssertEqual(rows.map(\.symbol), ["books.vertical", "play", "line.3.horizontal.decrease", "eye", "bell", "creditcard", "bolt",
                                           "globe", "stethoscope", "info"])
        let notifications = try XCTUnwrap(rows.first { $0.kind == .notifications })
        XCTAssertEqual(notifications.accessibilityID, "settingsRow-Notifications")
        XCTAssertEqual(notifications.tile, ColorTokens.accent)
        let explicit = try XCTUnwrap(rows.first { $0.kind == .explicitContent })
        XCTAssertEqual(explicit.accessibilityID, "settingsRow-Show explicit content")
        XCTAssertEqual(explicit.tile.dark, "#BF5AF2")
        XCTAssertEqual(explicit.tile.light, "#AF52DE")
        for row in rows {
            XCTAssertFalse(row.symbol.contains("circle"), row.symbol)
            for fill in [row.tile.dark, row.tile.light] {
                let color = try XCTUnwrap(ColorTokens.components(fill))
                let ratio = ColorTokensTests.ratio((1, 1, 1), (color.red, color.green, color.blue))
                XCTAssertGreaterThanOrEqual(ratio, 3, "ADR 0058 item 12: use a darker tile for \(row.title).")
            }
        }
    }

    /// ADR 0058 item 66.
    func testSavedFilterValueIsOffForBlankTextAndTrimmedTextElse() {
        for text in ["", "  ", "\n\t "] { XCTAssertEqual(SettingsRoot.savedFilterValue(text), "Off") }
        XCTAssertEqual(SettingsRoot.savedFilterValue("  -host:wavlake.com "), "-host:wavlake.com")
        let row = SettingsRoot.groups(downloadSettings: defaultDownloadSettings(), streamQuality: .high, walletConnected: false,
                                    autoBoostOn: false, savedFilterText: "", nodeHost: "node.example")[0][2]
        XCTAssertEqual(row.value, "Off")
    }
}
