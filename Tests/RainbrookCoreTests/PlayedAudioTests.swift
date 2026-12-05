import XCTest
@testable import RainbrookCore

final class PlayedAudioTests: XCTestCase {
    // ADR 0036 §Auto-boost of an on-demand item, item 1.
    func testHalfSecondStepsCountThirtySeconds() {
        var audio = PlayedAudio(itemID: UUID(), durationSeconds: 30)
        audio.resume(at: 0)
        for tick in 1...60 { audio.played(to: Double(tick) / 2) }
        XCTAssertEqual(audio.playedSeconds, 30, accuracy: 0.0001)
    }

    // ADR 0036 §Auto-boost of an on-demand item, item 1.
    func testSeekAddsNoTimeAndUnreportedForwardJumpAddsNoTime() {
        var audio = PlayedAudio(itemID: UUID(), durationSeconds: 120)
        audio.resume(at: 0)
        audio.played(to: 5)
        audio.played(to: 10)
        audio.seek(to: 100)
        audio.played(to: 105)
        audio.played(to: 110)
        XCTAssertEqual(audio.playedSeconds, 20)
        audio.played(to: 116)
        XCTAssertEqual(audio.playedSeconds, 20)
    }

    // ADR 0036 §Auto-boost of an on-demand item, item 1.
    func testSeekBackAndReplayCountAgain() {
        var audio = PlayedAudio(itemID: UUID(), durationSeconds: 20)
        audio.resume(at: 0)
        for tick in stride(from: 5, through: 20, by: 5) { audio.played(to: Double(tick)) }
        audio.seek(to: 0)
        for tick in stride(from: 5, through: 20, by: 5) { audio.played(to: Double(tick)) }
        XCTAssertEqual(audio.playedSeconds, 40)
    }

    // ADR 0036 §Auto-boost of an on-demand item, item 3.
    func testPreviousRestartKeepsCountAndCanReachBoostMoment() {
        var audio = PlayedAudio(itemID: UUID(), durationSeconds: 60)
        audio.resume(at: 0)
        audio.played(to: 5)
        audio.played(to: 10)
        audio.played(to: 15)
        audio.played(to: 20)
        audio.played(to: 25)
        audio.played(to: 30)
        audio.played(to: 35)
        audio.played(to: 40)
        audio.played(to: 45)
        audio.played(to: 50)
        audio.seek(to: 0)
        audio.played(to: 5)
        audio.played(to: 10)
        audio.played(to: 15)
        audio.played(to: 20)
        XCTAssertEqual(audio.playedSeconds, 70)
        XCTAssertTrue(audio.takeBoostMoment(minimumPlaySeconds: 60))
    }

    // ADR 0036 §Auto-boost of an on-demand item, item 8.
    func testPauseAndStationWaitKeepCountWithoutAddingTime() {
        var audio = PlayedAudio(itemID: UUID(), durationSeconds: 60)
        audio.resume(at: 0)
        for tick in 1...30 { audio.played(to: Double(tick)) }
        audio.pause()
        for tick in 31...40 { audio.played(to: Double(tick)) }
        XCTAssertEqual(audio.playedSeconds, 30)
        audio.resume(at: 30)
        for tick in 31...60 { audio.played(to: Double(tick)) }
        XCTAssertEqual(audio.playedSeconds, 60)
    }

    // ADR 0036 §Auto-boost of an on-demand item, item 6.
    func testShortTrackReachesThresholdAtEnd() {
        var audio = PlayedAudio(itemID: UUID(), durationSeconds: 45)
        audio.resume(at: 0)
        for tick in 1...44 { audio.played(to: Double(tick)) }
        audio.played(to: 44.6)
        audio.ended()
        XCTAssertEqual(audio.playedSeconds, 45, accuracy: 0.0001)
        XCTAssertEqual(audio.thresholdSeconds(minimumPlaySeconds: 60), 45)
        XCTAssertTrue(audio.takeBoostMoment(minimumPlaySeconds: 60))
    }

    // ADR 0036 §Auto-boost of an on-demand item, item 7.
    func testBoostMomentCanGiveTrueOnlyOnce() {
        var audio = PlayedAudio(itemID: UUID(), durationSeconds: 1)
        audio.resume(at: 0)
        audio.played(to: 1)
        XCTAssertTrue(audio.takeBoostMoment(minimumPlaySeconds: 1))
        XCTAssertFalse(audio.takeBoostMoment(minimumPlaySeconds: 1))
    }

    // ADR 0036 §Auto-boost of an on-demand item, item 7.
    func testNewPlayOfSameItemStartsAtZero() {
        let itemID = UUID()
        var first = PlayedAudio(itemID: itemID, durationSeconds: 10)
        first.resume(at: 0)
        first.played(to: 5)
        XCTAssertTrue(first.takeBoostMoment(minimumPlaySeconds: 0))
        let second = PlayedAudio(itemID: itemID, durationSeconds: 10)
        XCTAssertEqual(second.playedSeconds, 0)
        XCTAssertFalse(second.boosted)
    }

    // ADR 0036 §Auto-boost of an on-demand item, item 6.
    func testBelowThresholdAndZeroThreshold() {
        var audio = PlayedAudio(itemID: UUID(), durationSeconds: 60)
        audio.resume(at: 0)
        audio.played(to: 1)
        XCTAssertFalse(audio.takeBoostMoment(minimumPlaySeconds: 2))
        XCTAssertTrue(audio.takeBoostMoment(minimumPlaySeconds: 0))
    }
}
