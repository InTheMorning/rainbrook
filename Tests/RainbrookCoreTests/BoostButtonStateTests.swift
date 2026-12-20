import XCTest
@testable import RainbrookCore

final class BoostButtonStateTests: XCTestCase {
    func testStateForEachWalletAndTargetPair() {
        XCTAssertEqual(BoostButtonState(walletConnected: true, isBoostActive: true), .openSheet)
        XCTAssertEqual(BoostButtonState(walletConnected: true, isBoostActive: false), .inactive)
        XCTAssertEqual(BoostButtonState(walletConnected: false, isBoostActive: true), .openWallet)
        XCTAssertEqual(BoostButtonState(walletConnected: false, isBoostActive: false), .openWallet)
    }
}
