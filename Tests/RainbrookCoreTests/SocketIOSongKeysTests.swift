import XCTest
@testable import RainbrookCore

/// ADR 0038 rule 7: tests the trigger keys across Socket.IO connection gaps.
final class SocketIOSongKeysTests: XCTestCase {
    func testDifferentKeysAreGivenAndRepeatedKeysAreIgnored() {
        var keys = SocketIOSongKeys()
        XCTAssertEqual(keys.key("A"), .give("A"))
        XCTAssertEqual(keys.key("A"), .none)
        XCTAssertEqual(keys.key("B"), .give("B"))
    }

    func testDifferentKeyAfterGapRestartsTrigger() {
        var keys = SocketIOSongKeys()
        XCTAssertEqual(keys.key("A"), .give("A"))
        keys.status(.live)
        keys.status(.waiting(seconds: 1))
        keys.status(.connecting)
        keys.status(.live)
        XCTAssertEqual(keys.key("B"), .restart("B"))
    }

    func testSameKeyAfterGapKeepsTriggerCandidate() {
        var keys = SocketIOSongKeys()
        XCTAssertEqual(keys.key("A"), .give("A"))
        keys.status(.live)
        keys.status(.waiting(seconds: 1))
        keys.status(.connecting)
        keys.status(.live)
        XCTAssertEqual(keys.key("A"), .none)
    }

    func testGapBeforeFirstKeyGivesKey() {
        var keys = SocketIOSongKeys()
        keys.status(.live)
        keys.status(.waiting(seconds: 1))
        XCTAssertEqual(keys.key("A"), .give("A"))
    }

    func testRepeatedStateAfterGapEndsTheGap() {
        var keys = SocketIOSongKeys()
        XCTAssertEqual(keys.key("A"), .give("A"))
        XCTAssertEqual(keys.key("B"), .give("B"))
        keys.status(.live)
        keys.status(.connecting)
        keys.status(.live)
        keys.repeatedState()
        XCTAssertEqual(keys.key("C"), .give("C"))
    }

    func testNewSessionKeepsTheConnectionHistory() {
        var keys = SocketIOSongKeys()
        keys.status(.live)
        XCTAssertEqual(keys.key("A"), .give("A"))
        keys.newSession()
        XCTAssertEqual(keys.key("A"), .give("A"))
        XCTAssertEqual(keys.key("B"), .give("B"))
        keys.status(.connecting)
        keys.status(.live)
        XCTAssertEqual(keys.key("C"), .restart("C"))
    }

    func testResetMakesNextKeyNew() {
        var keys = SocketIOSongKeys()
        XCTAssertEqual(keys.key("A"), .give("A"))
        keys.reset()
        XCTAssertEqual(keys.key("A"), .give("A"))
    }

    func testKeysGiveOneCandidateAndRestartDropsIt() {
        var keys = SocketIOSongKeys()
        var trigger = BoostTrigger()
        XCTAssertEqual(keys.key("A"), .give("A"))
        XCTAssertNil(trigger.receiveIcyText("A", track: nil, at: 0))
        XCTAssertEqual(keys.key("B"), .give("B"))
        XCTAssertNil(trigger.receiveIcyText("B", track: nil, at: 10))
        XCTAssertEqual(keys.key(""), .give(""))
        XCTAssertEqual(
            trigger.receiveIcyText("", track: nil, at: 80),
            BoostTrigger.Completed(icyText: "B", track: nil, playedSeconds: 70)
        )

        XCTAssertEqual(keys.key("B"), .give("B"))
        XCTAssertNil(trigger.receiveIcyText("B", track: nil, at: 90))
        keys.status(.live)
        keys.status(.waiting(seconds: 1))
        XCTAssertEqual(keys.key("C"), .restart("C"))
        trigger.endSession()
        XCTAssertNil(trigger.receiveIcyText("C", track: nil, at: 100))
        XCTAssertNil(trigger.receiveIcyText("D", track: nil, at: 110))
    }
}
