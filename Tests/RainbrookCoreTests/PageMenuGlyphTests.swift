import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class PageMenuGlyphTests: XCTestCase {
    /// musicindex ADR 0166 R-PAGEHEADER-1 item 3: one glyph for each action, and the glyphs that the record names.
    func testEachPageActionHasItsOwnGlyph() {
        let items: [PageMenuItem] = [.playNext, .addToQueue, .download, .removeDownloads, .addToPlaylist, .follow,
                                     .autoBoost, .supportLinks, .select, .reverseOrder, .share, .report]
        let symbols = items.map(PageMenuGlyph.glyph) + [PageMenuGlyph.copyURL]
        XCTAssertEqual(Set(symbols).count, symbols.count, "musicindex ADR 0166 R-PAGEHEADER-1: two actions have one glyph.")
        XCTAssertEqual(PageMenuGlyph.glyph(.select), .symbol("checkmark.circle"))
        XCTAssertEqual(PageMenuGlyph.glyph(.reverseOrder), .symbol("arrow.up.arrow.down"))
        XCTAssertEqual(PageMenuGlyph.glyph(.playNext), SlideGlyph.forAction(.playNext, isPrivate: false).glyph)
        XCTAssertEqual(PageMenuGlyph.removeFromLibrary, .text)
    }
}
