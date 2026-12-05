import Foundation
import XCTest
@testable import RainbrookCore

final class OnDemandPlaysTests: XCTestCase {
    // ADR 0036 §Auto-boost of an on-demand item items 1, 3, 7 and 8.
    func testSeekRestartAndPauseKeepOnePlay() throws {
        var plays = OnDemandPlays()
        let item = UUID()
        XCTAssertNil(plays.start(itemID: item, durationSeconds: 120, at: 0))
        let id = try XCTUnwrap(plays.current?.id)
        plays.played(to: 5)
        plays.seek(to: 100)
        XCTAssertEqual(plays.current?.audio.playedSeconds, 5)
        plays.played(to: 105)
        XCTAssertNil(plays.start(itemID: item, durationSeconds: 120, at: 0))
        plays.played(to: 5)
        plays.pause()
        plays.played(to: 10)
        XCTAssertEqual(plays.current?.audio.playedSeconds, 15)
        XCTAssertNil(plays.start(itemID: item, durationSeconds: 120, at: 10))
        plays.played(to: 15)
        XCTAssertEqual(plays.current?.id, id)
        let moment = try XCTUnwrap(plays.leave(ended: false))
        XCTAssertEqual(moment.playID, id)
        XCTAssertEqual(moment.itemID, item)
        XCTAssertEqual(moment.playedSeconds, 20)
        XCTAssertEqual(moment.durationSeconds, 120)
        XCTAssertNil(plays.current)
        XCTAssertNil(plays.leave(ended: true))
    }

    // ADR 0036 §Auto-boost of an on-demand item items 3 and 7.
    func testDifferentItemGivesEarlierMomentAndStartsFromZero() throws {
        var plays = OnDemandPlays()
        let first = UUID(), second = UUID()
        plays.start(itemID: first, durationSeconds: nil, at: 0)
        let id = plays.current?.id
        plays.played(to: 5)
        let moment = try XCTUnwrap(plays.start(itemID: second, durationSeconds: 50, at: 20))
        XCTAssertEqual(moment.playID, id)
        XCTAssertEqual(moment.itemID, first)
        XCTAssertEqual(moment.playedSeconds, 5)
        XCTAssertNil(moment.durationSeconds)
        XCTAssertEqual(plays.current?.itemID, second)
        XCTAssertNotEqual(plays.current?.id, id)
        XCTAssertEqual(plays.current?.audio.playedSeconds, 0)
        plays.played(to: 25)
        XCTAssertEqual(plays.current?.audio.playedSeconds, 5)
        _ = plays.leave(ended: false)
        plays.start(itemID: first, durationSeconds: nil, at: 0)
        XCTAssertNotEqual(plays.current?.id, id)
        XCTAssertEqual(plays.current?.audio.playedSeconds, 0)
    }

    // ADR 0036 §Auto-boost of an on-demand item item 6 and §Acceptance criteria.
    func testShortSongCountsFinalStepAndReachesDefaultThreshold() throws {
        var plays = OnDemandPlays()
        plays.start(itemID: UUID(), durationSeconds: 45, at: 0)
        for second in 1...44 { plays.played(to: Double(second)) }
        let audio = try XCTUnwrap(plays.current?.audio)
        let moment = try XCTUnwrap(plays.leave(ended: true))
        XCTAssertEqual(moment.playedSeconds, 45)
        XCTAssertEqual(moment.playedSeconds, audio.thresholdSeconds(minimumPlaySeconds: 60))
        XCTAssertNil(plays.leave(ended: true))
    }
}
