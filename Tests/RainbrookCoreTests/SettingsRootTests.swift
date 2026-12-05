import XCTest
@testable import RainbrookCore

final class SettingsRootTests: XCTestCase {
    func testRowOrderAndAllSummaryValues() {
        for quality in StreamQuality.allCases {
            for connected in [false, true] {
                for enabled in [false, true] {
                    let rows = SettingsRoot.rows(
                        streamQuality: quality, walletConnected: connected, autoBoostOn: enabled
                    )
                    XCTAssertEqual(rows.map(\.kind), [.playback, .wallet, .boosts, .diagnostics])
                    XCTAssertEqual(rows.map(\.title), ["Playback", "Wallet", "Boosts", "Diagnostics"])
                    XCTAssertEqual(rows.map(\.value), [
                        quality.label, connected ? "Connected" : "Not connected",
                        enabled ? "Auto-boost on" : "Auto-boost off", nil
                    ])
                }
            }
        }
    }
}
