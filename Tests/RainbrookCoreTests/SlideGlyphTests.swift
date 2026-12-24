import MusicIndexFFI
import RainbrookCore
import XCTest

final class SlideGlyphTests: XCTestCase {
    func testActionsGivePlainGlyphsAndSlideColors() {
        let cases: [(TrackRowAction, String, String?)] = [
            (.playNext, "text.line.first.and.arrowtriangle.forward", "#BF5AF2"),
            (.addToQueue, "text.line.last.and.arrowtriangle.forward", "#C45F00"),
            (.download, "arrow.down.to.line", "#0A84FF"),
            (.addToLibrary, "plus", "#248A3D"),
            (.removeDownload, "icloud.slash", "#636366"),
            (.removeFromLibrary, "minus", "#636366"),
            (.removeFromPlaylist, "trash", "#FF453A"),
            (.removeFromUpNext, "trash", "#FF453A"),
            (.addToPlaylist, "text.badge.plus", nil),
            (.copyRssUrl, "doc.on.doc", nil),
            (.report, "exclamationmark.bubble", nil)
        ]

        for (action, symbol, hex) in cases {
            let glyph = SlideGlyph.forAction(action)
            XCTAssertEqual(glyph.symbol, symbol)
            XCTAssertFalse(glyph.symbol.split(separator: ".").contains("circle"))
            XCTAssertEqual(glyph.tint?.light, hex)
            XCTAssertEqual(glyph.tint?.dark, hex)
        }
    }
}
