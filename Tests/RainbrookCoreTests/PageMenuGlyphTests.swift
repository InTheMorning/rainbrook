import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class PageMenuGlyphTests: XCTestCase {
    /// musicindex ADR 0166 R-PAGEHEADER-1 item 3: one glyph for each action, and the glyphs that the record names.
    func testEachPageActionHasItsOwnGlyph() {
        let items: [PageMenuItem] = [.playNext, .addToQueue, .download, .removeDownloads, .addToPlaylist, .follow,
                                     .autoBoost, .supportLinks, .select, .reverseOrder, .share, .report]
        let symbols = items.map(PageMenuGlyph.symbol) + [PageMenuGlyph.copyURL, PageMenuGlyph.removeFromLibrary]
        XCTAssertEqual(Set(symbols).count, symbols.count, "musicindex ADR 0166 R-PAGEHEADER-1: two actions have one glyph.")
        XCTAssertEqual(PageMenuGlyph.symbol(.select), "checkmark.circle")
        XCTAssertEqual(PageMenuGlyph.symbol(.reverseOrder), "arrow.up.arrow.down")
        XCTAssertEqual(PageMenuGlyph.symbol(.playNext), SlideGlyph.forAction(.playNext).symbol)
        XCTAssertEqual(PageMenuGlyph.removeFromLibrary, "minus")
    }
}
