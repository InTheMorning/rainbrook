import MusicIndexFFI
import RainbrookCore
import XCTest

final class MainControlSymbolTests: XCTestCase {
    func testPlayerAndTrayShowCircleSymbols() {
        let message = "musicindex ADR 0154 R-GLYPH-1 item 8: the player and the tray use the filled circle symbols. "
            + "Restore the symbol in MainControlSymbol.swift."
        XCTAssertEqual(MainControl.play.symbol, "play.circle.fill", message)
        XCTAssertEqual(MainControl.pause.symbol, "pause.circle.fill", message)
        XCTAssertEqual(MainControl.stop.symbol, "stop.circle.fill", message)
    }
}
