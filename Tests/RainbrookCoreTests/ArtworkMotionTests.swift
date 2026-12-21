import XCTest
import RainbrookCore

final class ArtworkMotionTests: XCTestCase {
    func testAnimationNeedsMultipleFramesAndBothSettingsOff() {
        XCTAssertFalse(ArtworkMotion.animates(frameCount: 0, reduceMotion: false, lowPower: false))
        XCTAssertFalse(ArtworkMotion.animates(frameCount: 1, reduceMotion: false, lowPower: false))
        XCTAssertTrue(ArtworkMotion.animates(frameCount: 2, reduceMotion: false, lowPower: false))
        XCTAssertFalse(ArtworkMotion.animates(frameCount: 2, reduceMotion: true, lowPower: false))
        XCTAssertFalse(ArtworkMotion.animates(frameCount: 2, reduceMotion: false, lowPower: true))
        XCTAssertFalse(ArtworkMotion.animates(frameCount: 2, reduceMotion: true, lowPower: true))
    }
}
