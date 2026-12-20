import XCTest
@testable import RainbrookCore

final class SettingsRootTests: XCTestCase {
    func testRowOrderAndAllSummaryValues() {
        for download in [false, true] {
            for quality in StreamQuality.allCases {
                for connected in [false, true] {
                    for enabled in [false, true] {
                        let rows = SettingsRoot.rows(
                            downloadWhatYouAdd: download, streamQuality: quality, walletConnected: connected, autoBoostOn: enabled,
                            savedFilterText: "-host:wavlake.com"
                        )
                        XCTAssertEqual(rows.map(\.kind), [.library, .playback, .wallet, .boosts, .savedFilter, .diagnostics, .about])
                        XCTAssertEqual(rows.map(\.title), ["Library", "Playback", "Wallet", "Boosts", "Saved filter", "Diagnostics",
                                                         "About"])
                        XCTAssertEqual(rows.map(\.value), [
                            download ? "On" : "Off", quality.label, connected ? "Connected" : "Not connected",
                            enabled ? "Auto-boost on" : "Auto-boost off", "-host:wavlake.com", nil, nil
                        ])
                    }
                }
            }
        }
    }

    /// ADR 0048 item 66.
    func testSavedFilterValueIsOffForBlankTextAndTrimmedTextElse() {
        for text in ["", "  ", "\n\t "] { XCTAssertEqual(SettingsRoot.savedFilterValue(text), "Off") }
        XCTAssertEqual(SettingsRoot.savedFilterValue("  -host:wavlake.com "), "-host:wavlake.com")
        let row = SettingsRoot.rows(downloadWhatYouAdd: false, streamQuality: .high, walletConnected: false,
                                    autoBoostOn: false, savedFilterText: "")[4]
        XCTAssertEqual(row.value, "Off")
    }
}
