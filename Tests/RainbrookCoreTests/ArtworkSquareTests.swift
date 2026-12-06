import XCTest
@testable import RainbrookCore

final class ArtworkSquareTests: XCTestCase {
    func testNarrowWidthGivesTheWidth() {
        XCTAssertEqual(ArtworkSquare.side(width: 345, height: 500), 345)
    }

    func testShortHeightGivesTheHeight() {
        XCTAssertEqual(ArtworkSquare.side(width: 345, height: 240), 240)
    }

    func testLargeSpaceGivesTheMaximum() {
        XCTAssertEqual(ArtworkSquare.side(width: 800, height: 900), ArtworkSquare.maximumSide)
    }

    func testNilAndInfiniteGiveNoLimit() {
        XCTAssertEqual(ArtworkSquare.side(width: nil, height: nil), ArtworkSquare.maximumSide)
        XCTAssertEqual(ArtworkSquare.side(width: .infinity, height: 200), 200)
    }

    func testZeroAndNegativeGiveZero() {
        XCTAssertEqual(ArtworkSquare.side(width: 0, height: 300), 0)
        XCTAssertEqual(ArtworkSquare.side(width: 300, height: -10), 0)
    }
}
