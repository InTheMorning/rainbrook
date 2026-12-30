import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class PageMenuGlyphTests: XCTestCase {
    /// musicindex ADR 0166 R-PAGEHEADER-1 item 3: one glyph for each action, and the glyphs that the record names.
    /// Follow is not in the list. It has the plus of Add to Library until its open point 8 closes.
    func testEachPageActionHasItsOwnGlyph() {
        let items: [PageMenuItem] = [.playNext, .addToQueue, .addToLibrary, .download, .stopDownloads, .removeDownloads,
                                     .addToPlaylist, .autoBoost, .supportLinks, .select, .reverseOrder, .share,
                                     .removeFromLibrary, .report]
        let symbols = items.map(PageMenuGlyph.glyph) + [PageMenuGlyph.copyURL]
        XCTAssertEqual(Set(symbols).count, symbols.count, "musicindex ADR 0166 R-PAGEHEADER-1: two actions have one glyph.")
        XCTAssertEqual(PageMenuGlyph.glyph(.select), .symbol("checkmark.circle"))
        XCTAssertEqual(PageMenuGlyph.glyph(.reverseOrder), .symbol("arrow.up.arrow.down"))
        XCTAssertEqual(PageMenuGlyph.glyph(.playNext), SlideGlyph.forAction(.playNext, isPrivate: false).glyph)
        XCTAssertEqual(PageMenuGlyph.removePrivateFromLibrary, .text)
        XCTAssertEqual(PageMenuGlyph.glyph(.removeFromLibrary), RemovalAction.fromLibrary(isPrivate: false).glyph)
        XCTAssertEqual(PageMenuGlyph.glyph(.stopDownloads), .symbol("stop.fill"))
    }
}
