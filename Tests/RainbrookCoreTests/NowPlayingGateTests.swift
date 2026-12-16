import XCTest
@testable import RainbrookCore

/// Energy audit item E4: Now Playing gets data only on a change, and no second task runs while paused.
final class NowPlayingGateTests: XCTestCase {
    private func values(rate: Double = 1, elapsed: Double? = 10, title: String = "Song",
                        artworkVersion: Int = 0) -> NowPlayingValues {
        NowPlayingValues(title: title, artist: "Artist", album: nil, isLiveStream: false, rate: rate,
                         duration: 200, elapsed: elapsed, artworkVersion: artworkVersion)
    }

    func testFirstValuesAreSent() {
        var gate = NowPlayingGate()
        XCTAssertTrue(gate.shouldSend(values(), at: 0))
    }

    func testPlaybackSecondsWithNoChangeSendNothing() {
        var gate = NowPlayingGate()
        XCTAssertTrue(gate.shouldSend(values(elapsed: 10), at: 100))
        for second in 1...300 {
            XCTAssertFalse(gate.shouldSend(values(elapsed: 10 + Double(second)), at: 100 + Double(second)),
                           "second \(second)")
        }
    }

    func testPausedSecondsWithNoChangeSendNothing() {
        var gate = NowPlayingGate()
        XCTAssertTrue(gate.shouldSend(values(rate: 0, elapsed: 42), at: 0))
        for second in 1...300 {
            XCTAssertFalse(gate.shouldSend(values(rate: 0, elapsed: 42), at: Double(second)))
        }
    }

    func testSeekIsSent() {
        var gate = NowPlayingGate()
        XCTAssertTrue(gate.shouldSend(values(elapsed: 10), at: 0))
        XCTAssertTrue(gate.shouldSend(values(elapsed: 90), at: 1))
        XCTAssertFalse(gate.shouldSend(values(elapsed: 91), at: 2))
    }

    func testRateTitleArtworkAndDurationChangesAreSent() {
        var gate = NowPlayingGate()
        XCTAssertTrue(gate.shouldSend(values(), at: 0))
        XCTAssertTrue(gate.shouldSend(values(rate: 0, elapsed: 10), at: 0))
        XCTAssertTrue(gate.shouldSend(values(rate: 0, elapsed: 10, title: "Next"), at: 1))
        XCTAssertTrue(gate.shouldSend(values(rate: 0, elapsed: 10, title: "Next", artworkVersion: 1), at: 2))
        var longer = values(rate: 0, elapsed: 10, title: "Next", artworkVersion: 1)
        longer.duration = 300
        XCTAssertTrue(gate.shouldSend(longer, at: 3))
    }

    func testStationWithNoElapsedTimeSendsOnlyChanges() {
        var gate = NowPlayingGate()
        var station = values(elapsed: nil)
        station.isLiveStream = true
        XCTAssertTrue(gate.shouldSend(station, at: 0))
        XCTAssertFalse(gate.shouldSend(station, at: 1))
        station.title = "Next"
        XCTAssertTrue(gate.shouldSend(station, at: 2))
    }

    func testResetSendsAgain() {
        var gate = NowPlayingGate()
        XCTAssertTrue(gate.shouldSend(values(), at: 0))
        gate.reset()
        XCTAssertTrue(gate.shouldSend(values(), at: 0))
    }

    func testNoWindowTaskRunsWhilePaused() {
        XCTAssertFalse(PlayerTicks.windowTaskRuns(isTrack: false, paused: true))
        XCTAssertFalse(PlayerTicks.windowTaskRuns(isTrack: true, paused: true))
    }

    func testTrackPlaybackHasOneClock() {
        XCTAssertFalse(PlayerTicks.windowTaskRuns(isTrack: true, paused: false))
        XCTAssertTrue(PlayerTicks.windowTaskRuns(isTrack: false, paused: false))
    }
}
