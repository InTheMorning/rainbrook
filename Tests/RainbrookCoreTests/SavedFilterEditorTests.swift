import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0058 items 70 to 73.
@MainActor
final class SavedFilterEditorTests: XCTestCase {
    private func makeStore() -> (SavedCatalogFilter, UserDefaults) {
        let defaults = UserDefaults(suiteName: "saved-filter-editor-\(UUID())")!
        return (SavedCatalogFilter(defaults: defaults), defaults)
    }

    func testSaveTrimsAndStoresTextWithNoError() {
        let (store, defaults) = makeStore()
        let editor = SavedFilterEditor(store: store)
        XCTAssertEqual(editor.text, "")
        editor.edit("  -host:wavlake.com  ")
        editor.save()
        XCTAssertEqual(editor.text, "-host:wavlake.com")
        XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "-host:wavlake.com")
        XCTAssertEqual(store.text, "-host:wavlake.com")
        XCTAssertTrue(editor.errors.isEmpty)
        XCTAssertTrue(editor.warnings.isEmpty)
        XCTAssertEqual(SavedFilterEditor(store: store).text, "-host:wavlake.com", "A new page shows the saved text.")
    }

    func testErrorKeepsPreviousTextAndShowsTheError() {
        let (store, defaults) = makeStore()
        store.save("-host:wavlake.com")
        let editor = SavedFilterEditor(store: store)
        editor.edit("rain")
        editor.save()
        XCTAssertEqual(editor.errors, savedFilterCheck(text: "rain", language: "en").errors)
        XCTAssertEqual(editor.errors, ["The saved filter cannot use \"rain\". Put - before it to hide it."],
                       "musicindex-lib 367b723 gives this text. scripts/build-musicindex-ffi.sh sets the pin.")
        XCTAssertEqual(editor.text, "rain", "The field keeps the text with the error.")
        XCTAssertEqual(store.text, "-host:wavlake.com")
        XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "-host:wavlake.com")
        XCTAssertEqual(SettingsRoot.savedFilterValue(store.text), "-host:wavlake.com",
                       "The row shows the previous saved text.")
    }

    func testWarningStoresTextAndShowsTheWarning() {
        let (store, defaults) = makeStore()
        let editor = SavedFilterEditor(store: store)
        editor.edit("-host:wavlake")
        editor.save()
        XCTAssertTrue(editor.errors.isEmpty)
        XCTAssertFalse(editor.warnings.isEmpty)
        XCTAssertEqual(editor.warnings, savedFilterCheck(text: "-host:wavlake", language: "en").warnings)
        XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "-host:wavlake")
    }

    func testChangeOfTextRemovesShownMessages() {
        let (store, _) = makeStore()
        let editor = SavedFilterEditor(store: store)
        editor.edit("rain")
        editor.save()
        XCTAssertFalse(editor.errors.isEmpty)
        editor.edit("rain")
        XCTAssertFalse(editor.errors.isEmpty, "The same text is not a change.")
        editor.edit("rai")
        XCTAssertTrue(editor.errors.isEmpty)
        editor.edit("-host:wavlake")
        editor.save()
        XCTAssertFalse(editor.warnings.isEmpty)
        editor.edit("-host:wavlake.")
        XCTAssertTrue(editor.warnings.isEmpty)
    }

    func testClearedTextTurnsTheFilterOff() {
        let (store, defaults) = makeStore()
        store.save("-host:wavlake.com")
        let editor = SavedFilterEditor(store: store)
        editor.edit("   ")
        editor.save()
        XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "")
        XCTAssertEqual(store.filter.text, "")
        XCTAssertEqual(SettingsRoot.savedFilterValue(store.text), "Off")
    }

    func testSaveChangesCurvedQuotesToStraightQuotes() {
        let (store, defaults) = makeStore()
        let editor = SavedFilterEditor(store: store)
        editor.edit("-artist:\u{201C}The Band\u{201D}")
        editor.save()
        XCTAssertEqual(store.text, "-artist:\"The Band\"")
        defaults.set("-artist:\u{201C}Old\u{201D}", forKey: SavedCatalogFilter.key)
        XCTAssertEqual(SavedCatalogFilter(defaults: defaults).text, "-artist:\"Old\"", "A text of an earlier app version")
    }
}
