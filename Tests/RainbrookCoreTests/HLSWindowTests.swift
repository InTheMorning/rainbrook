import XCTest
@testable import RainbrookCore

final class HLSWindowTests: XCTestCase {
    func testStationWindowCalculatesOffsetsAndControls() throws {
        let window = try XCTUnwrap(HLSWindow(start: 1000, liveEdge: 1120, targetDuration: 4, bufferSetting: 30))
        XCTAssertEqual(window.length, 120)
        XCTAssertEqual(window.effectiveOffset, 30)
        XCTAssertEqual(window.latestPosition, 1108)
        XCTAssertEqual(window.goLivePosition, 1090)
        XCTAssertEqual(window.backPosition(from: 1010), 1000)
        XCTAssertEqual(window.clamp(1115), 1108)
        XCTAssertEqual(window.distanceBehind(1081), 39)
        XCTAssertTrue(window.showsGoLive(at: 1081))
        XCTAssertEqual(window.distanceBehind(1083), 37)
        XCTAssertFalse(window.showsGoLive(at: 1083))
        XCTAssertTrue(window.contains(1000))
        XCTAssertFalse(window.contains(999))
    }

    func testThreeTargetDurationsSetMinimumOffset() throws {
        let window = try XCTUnwrap(HLSWindow(start: 0, liveEdge: 100, targetDuration: 4, bufferSetting: 5))
        XCTAssertEqual(window.effectiveOffset, 12)
    }

    func testShortRangeLimitsOffsetAndPosition() throws {
        let window = try XCTUnwrap(HLSWindow(start: 10, liveEdge: 20, targetDuration: 4, bufferSetting: 30))
        XCTAssertEqual(window.effectiveOffset, 10)
        XCTAssertEqual(window.latestPosition, 10)
        XCTAssertEqual(window.clamp(15), 10)
    }

    func testInvalidWindowInputsGiveNil() {
        XCTAssertNil(HLSWindow(start: 1, liveEdge: 1, targetDuration: 4, bufferSetting: 30))
        XCTAssertNil(HLSWindow(start: 0, liveEdge: 10, targetDuration: 0, bufferSetting: 30))
        XCTAssertNil(HLSWindow(start: .nan, liveEdge: 10, targetDuration: 4, bufferSetting: 30))
    }
}
