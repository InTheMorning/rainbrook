import XCTest
@testable import RainbrookCore

final class ArtworkSquareTests: XCTestCase {
    func testNarrowWidthGivesTheWidth() {
        XCTAssertEqual(ArtworkSquare.side(width: 345, height: 500), 345)
    }

    func testShortHeightGivesTheHeight() {
        XCTAssertEqual(ArtworkSquare.side(width: 345, height: 240), 240)
    }

    /// musicindex ADR 0165 R-VIDEO-4 item 3: no maximum makes the square smaller than the content width.
    func testAWidePhoneGivesTheContentWidth() {
        XCTAssertEqual(ArtworkSquare.side(width: 408, height: 500), 408)
        XCTAssertEqual(ArtworkSquare.side(width: 370, height: .infinity), 370)
    }

    func testNilAndInfiniteGiveNoLimit() {
        XCTAssertEqual(ArtworkSquare.side(width: nil, height: nil), ArtworkSquare.idealSide)
        XCTAssertEqual(ArtworkSquare.side(width: .infinity, height: 200), 200)
    }

    func testZeroAndNegativeGiveZero() {
        XCTAssertEqual(ArtworkSquare.side(width: 0, height: 300), 0)
        XCTAssertEqual(ArtworkSquare.side(width: 300, height: -10), 0)
    }

    /// musicindex ADR 0165 R-VIDEO-1 item 2.
    func testThePictureKeepsItsShapeInTheSquare() {
        XCTAssertEqual(ArtworkSquare.picture(aspect: 16.0 / 9, side: 320).width, 320)
        XCTAssertEqual(ArtworkSquare.picture(aspect: 16.0 / 9, side: 320).height, 180, accuracy: 0.001)
        XCTAssertEqual(ArtworkSquare.picture(aspect: 9.0 / 16, side: 320).width, 180, accuracy: 0.001)
        XCTAssertEqual(ArtworkSquare.picture(aspect: 9.0 / 16, side: 320).height, 320)
        XCTAssertEqual(ArtworkSquare.picture(aspect: 0, side: 320).width, 320)
    }
}
