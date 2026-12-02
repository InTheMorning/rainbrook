import XCTest
@testable import RainbrookCore

final class HLSMediaPlaylistTests: XCTestCase {
    func testCRLFMediaPlaylistGivesTargetDuration() {
        XCTAssertEqual(HLSMediaPlaylist.targetDuration(in: "#EXTM3U\r\n#EXT-X-TARGETDURATION:6\r\n#EXTINF:6,\r\na.ts"), 6)
    }
    func testMissingHeaderGivesNil() {
        XCTAssertNil(HLSMediaPlaylist.targetDuration(in: "#EXT-X-TARGETDURATION:6\n"))
    }
    func testMissingTagGivesNil() {
        XCTAssertNil(HLSMediaPlaylist.targetDuration(in: "#EXTM3U\n#EXTINF:6,\na.ts"))
    }
    func testInvalidTargetDurationGivesNil() {
        XCTAssertNil(HLSMediaPlaylist.targetDuration(in: "#EXTM3U\n#EXT-X-TARGETDURATION:abc"))
    }
}
