import XCTest
import MusicIndexFFI
@testable import RainbrookCore

/// ADR 0053: the driver gives the lib limits to the player. The lib case files test the limits themselves.
@MainActor
final class PlaybackLimitsDriverTests: XCTestCase {
    private var clock = 0.0
    private var log: [String] = []

    private func makeDriver() -> PlaybackLimitsDriver {
        let driver = PlaybackLimitsDriver(now: { [unowned self] in self.clock })
        driver.onAction = { [unowned self] action in
            switch action {
            case .releaseAtPauseLimit: self.log.append("release")
            case .stopAtDropLimit: self.log.append("stop")
            case .failAtStallBudget: self.log.append("fail")
            case .startChime, .stopChime: self.log.append("chime action")
            }
        }
        driver.onChimeAllowed = { [unowned self] in self.log.append("chime \($0)") }
        return driver
    }

    /// MC1: the pause limit gives the release action, and `Released` closes the relay session.
    func testPauseLimitReleases() {
        let driver = makeDriver()
        driver.send(LimitsEvent.pause)
        XCTAssertEqual(driver.view.nextDeadline, 300)
        clock = 299
        driver.time()
        XCTAssertEqual(log, [])
        clock = 300
        driver.time()
        XCTAssertEqual(log, ["release"])
        XCTAssertEqual(driver.view.phase, .released)
        XCTAssertNil(driver.view.nextDeadline)
        XCTAssertFalse(RelaySessionRule.keepsRelaySession(.released))
        XCTAssertTrue(RelaySessionRule.keepsRelaySession(.paused))
    }

    /// MC1 and ADR 0053 §The pause limit item 3: the main control of `Released` is Play.
    func testReleasedShowsPlay() {
        for source in [TransportSource.track, .hlsStation] {
            XCTAssertEqual(transportMainControl(source: source, state: .released), .play)
        }
    }

    /// MC4: a drop that ends 10 s after its start leaves no chime that plays.
    func testDropThatEndsAfterTenSecondsLeavesNoChime() {
        let driver = makeDriver()
        driver.send(LimitsEvent.dropStart)
        clock = 3
        driver.time()
        XCTAssertTrue(driver.view.chimeAllowed)
        clock = 10
        driver.send(LimitsEvent.dropEnd)
        XCTAssertFalse(driver.view.chimeAllowed)
        XCTAssertEqual(log, ["chime true", "chime false"])
    }

    /// MC4: an event that ends the drop after a missed timer gives no chime, also with StartChime first.
    func testLateDropEndGivesNoChime() {
        let driver = makeDriver()
        driver.send(LimitsEvent.dropStart)
        clock = 10
        driver.send(LimitsEvent.dropEnd)
        XCTAssertFalse(driver.view.chimeAllowed)
        XCTAssertFalse(log.contains("chime true"))
        XCTAssertFalse(log.contains("chime action"))
    }

    /// MC5: a Time after a suspension past the pause limit releases before Play starts the new item.
    func testSuspensionPastThePauseLimitReleasesBeforePlay() {
        let driver = makeDriver()
        driver.send(LimitsEvent.pause)
        clock = 3600
        driver.beforePlay()
        log.append("select play at \(driver.view.phase)")
        driver.send(LimitsEvent.play)
        XCTAssertEqual(log, ["release", "select play at released"])
        XCTAssertEqual(driver.view.phase, LimitsPhase.none)
    }

    /// The chime of a drop stops 30 s after it starts, and the drop limit stops at 300 s. The lib gives the text of that state.
    func testDropChimeAndDropLimit() {
        let driver = makeDriver()
        driver.send(LimitsEvent.dropStart)
        clock = 3
        driver.time()
        clock = 33
        driver.time()
        XCTAssertFalse(driver.view.chimeAllowed)
        clock = 300
        driver.time()
        XCTAssertEqual(log, ["chime true", "chime false", "stop"])
        XCTAssertEqual(PlaybackState.failedAtDropLimit.errorMessage,
                       "The network did not come back within 5 minutes. Tap Play to continue.")
        XCTAssertNotNil(PlaybackState.failedAtStallBudget.errorMessage)
        XCTAssertFalse(RelaySessionRule.keepsRelaySession(.failedAtDropLimit))
    }

    func testClockGivesSeconds() {
        XCTAssertEqual(LimitsClock.seconds(.milliseconds(1500)), 1.5, accuracy: 1e-9)
    }
}
