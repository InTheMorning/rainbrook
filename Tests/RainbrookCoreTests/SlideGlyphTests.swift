import Foundation
import MusicIndexFFI
import RainbrookCore
import XCTest

final class SlideGlyphTests: XCTestCase {
    private let playlist = ActionGlyph.slashed("music.note.list", shift: 0.06)
    private let queue = ActionGlyph.slashed("list.bullet", shift: 0.06)
    private let library = ActionGlyph.slashed("square.stack", shift: 0)
    private let download = ActionGlyph.slashed("arrow.down.to.line", shift: 0.1)

    func testActionsGivePlainGlyphsAndSlideColors() {
        let cases: [(TrackRowAction, ActionGlyph, String?)] = [
            (.playNext, .symbol("text.line.first.and.arrowtriangle.forward"), "#BF5AF2"),
            (.addToQueue, .symbol("text.line.last.and.arrowtriangle.forward"), "#C45F00"),
            (.download, .symbol("arrow.down.to.line"), "#0A84FF"),
            (.addToLibrary, .symbol("plus"), "#248A3D"),
            (.removeDownload, download, "#636366"),
            (.removeFromLibrary, library, "#636366"),
            (.removeFromPlaylist, playlist, "#FF453A"),
            (.removeFromUpNext, queue, "#FF453A"),
            (.addToPlaylist, .symbol("text.badge.plus"), nil),
            (.copyRssUrl, .symbol("doc.on.doc"), nil),
            (.report, .symbol("exclamationmark.bubble"), nil)
        ]

        for (action, glyph, hex) in cases {
            let style = SlideGlyph.forAction(action, isPrivate: false)
            XCTAssertEqual(style.glyph, glyph)
            XCTAssertEqual(style.tint?.light, hex)
            XCTAssertEqual(style.tint?.dark, hex)
        }
    }

    /// Operator decision, 2026-12-29. Before it, one removal had different symbols on two surfaces.
    func testEachRemovalHasOneGlyph() {
        let cases: [(RemovalAction, ActionGlyph)] = [
            (.fromPlaylist, playlist), (.fromQueue, queue), (.fromLibrary(isPrivate: false), library),
            (.download, download), (.fromLibrary(isPrivate: true), .text), (.deletePlaylist, .text), (.deleteStation, .text)
        ]
        for (removal, glyph) in cases { XCTAssertEqual(removal.glyph, glyph, "\(removal)") }
        XCTAssertEqual(PageMenuGlyph.glyph(.removeDownloads), download)
    }

    /// A private track shows only text for the action that deletes its feed. Its other removals keep their symbols.
    func testPrivateTrackHasTextOnlyForTheLibraryRemoval() {
        XCTAssertEqual(SlideGlyph.forAction(.removeFromLibrary, isPrivate: true).glyph, .text)
        for action in [TrackRowAction.removeDownload, .removeFromPlaylist, .removeFromUpNext] {
            XCTAssertEqual(SlideGlyph.forAction(action, isPrivate: true).glyph,
                           SlideGlyph.forAction(action, isPrivate: false).glyph)
        }
    }

    func testNoSurfaceSelectsItsOwnRemovalSymbol() throws {
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Rainbrook")
        for name in try FileManager.default.contentsOfDirectory(atPath: folder.path) where name.hasSuffix(".swift") {
            let text = try String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
            for symbol in ["\"trash\"", "\"minus\"", "\"icloud.slash\""] {
                XCTAssertFalse(text.contains(symbol),
                               "musicindex ADR 0154: \(name) has \(symbol). Use RemovalAction.glyph with ActionLabel.")
            }
        }
    }
}
