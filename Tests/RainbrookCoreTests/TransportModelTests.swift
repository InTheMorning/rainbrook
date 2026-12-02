import XCTest
@testable import RainbrookCore

final class TransportModelTests: XCTestCase {
    private let states: [PlaybackState] = [
        .stopped, .connecting, .playing, .paused, .interrupted, .failed("failure")
    ]

    func testIcecastControlsAndCommands() {
        let model = TransportModel(source: .icecastStation)
        XCTAssertFalse(model.hasWindow)
        XCTAssertEqual(model.lockCommands, [.play, .pause, .stop, .togglePlayPause])
        XCTAssertEqual(TransportModel.skipBackwardSeconds, 15)
        XCTAssertEqual(states.map(model.mainControl), [.play, .stop, .stop, .stop, .stop, .play])
    }

    func testHLSControlsAndCommands() {
        let model = TransportModel(source: .hlsStation)
        XCTAssertTrue(model.hasWindow)
        XCTAssertEqual(model.lockCommands, [.play, .pause, .togglePlayPause, .skipBackward])
        XCTAssertEqual(states.map(model.mainControl), [.play, .pause, .pause, .play, .play, .play])
    }
}
