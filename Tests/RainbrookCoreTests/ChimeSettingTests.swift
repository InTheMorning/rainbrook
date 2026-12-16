import Foundation
import XCTest
@testable import RainbrookCore

final class ChimeSettingTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        suiteName = "ChimeSettingTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testChimeIsEnabledByDefault() {
        XCTAssertTrue(ChimeSetting(defaults: defaults).isEnabled)
    }

    func testDisabledChimeIsSaved() {
        ChimeSetting(defaults: defaults).isEnabled = false
        XCTAssertFalse(ChimeSetting(defaults: defaults).isEnabled)
    }

    func testChimePlaysOnlyWhileConnecting() {
        let states: [PlaybackState] = [.stopped, .connecting, .playing, .paused, .released, .interrupted,
                                       .failed(message: "Error")]
        for state in states {
            XCTAssertEqual(ChimeSetting.shouldPlay(state: state, enabled: true, dropChime: nil), state == .connecting)
            XCTAssertFalse(ChimeSetting.shouldPlay(state: state, enabled: false, dropChime: nil))
        }
    }

    /// ADR 0021 §The chime: the start phase has no delay.
    func testStartPhaseChimePlaysAtOnce() {
        XCTAssertTrue(ChimeSetting.shouldPlay(state: .connecting, enabled: true, dropChime: nil))
    }

    /// ADR 0053: in the played phase, the lib view gives the chime of the drop.
    func testPlayedPhaseChimeFollowsTheLibView() {
        XCTAssertFalse(ChimeSetting.shouldPlay(state: .connecting, enabled: true, dropChime: false))
        XCTAssertTrue(ChimeSetting.shouldPlay(state: .connecting, enabled: true, dropChime: true))
        XCTAssertFalse(ChimeSetting.shouldPlay(state: .playing, enabled: true, dropChime: true))
        XCTAssertFalse(ChimeSetting.shouldPlay(state: .connecting, enabled: false, dropChime: true))
    }
}
