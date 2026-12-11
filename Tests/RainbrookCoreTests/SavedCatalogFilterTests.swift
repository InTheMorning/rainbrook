import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class SavedCatalogFilterTests: XCTestCase {
    @MainActor
    func testSaveChecksWarningsAndKeepsPreviousTextOnErrors() {
        let defaults = UserDefaults(suiteName: "saved-filter-\(UUID())")!
        let model = SavedCatalogFilter(defaults: defaults)
        XCTAssertEqual(model.text, "")
        XCTAssertTrue(model.save("-host:wavlake.com").errors.isEmpty)
        XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "-host:wavlake.com")
        let warning = model.save("-host:wavlake")
        XCTAssertTrue(warning.errors.isEmpty)
        XCTAssertEqual(warning.warnings, savedFilterCheck(text: "-host:wavlake").warnings)
        XCTAssertFalse(warning.warnings.isEmpty)
        for text in ["kind:playlist", "dataman"] {
            XCTAssertFalse(model.save(text).errors.isEmpty)
            XCTAssertEqual(model.text, "-host:wavlake")
            XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "-host:wavlake")
        }
        XCTAssertTrue(model.save("").errors.isEmpty)
        XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "")
        XCTAssertNil(model.filter)
    }

    func testListFilterAndStateText() {
        let fields = FilterFields(search: [:], lists: [:])
        for text in ["", "  ", "\n\t"] { XCTAssertNil(SavedCatalogFilter.listFilter(text: text, fields: fields)) }
        XCTAssertEqual(SavedCatalogFilter.listFilter(text: "-host:wavlake.com", fields: fields),
                       ListFilter(text: "-host:wavlake.com", fields: fields))
        XCTAssertNil(FilterStateText.line(.off))
        XCTAssertNil(FilterStateText.line(.full))
        XCTAssertEqual(FilterStateText.line(.partial(missing: ["host:"], note: "Partial note")), "Partial note")
        XCTAssertEqual(FilterStateText.line(.tooManyExclusions(note: "Exclusions note")), "Exclusions note")
        XCTAssertEqual(FilterStateText.line(.noRow), "No result. The saved filter removes each row.")
        XCTAssertNil(FilterStateText.libraryLine([]))
        XCTAssertEqual(FilterStateText.libraryLine(["role:", "-role:"]),
                       "This list does not apply role:, -role: of the saved filter")
    }

    @MainActor
    func testSubscriptionIncludesNodeAndDefaultsChanges() async {
        let defaults = UserDefaults(suiteName: "saved-filter-\(UUID())")!
        let model = SavedCatalogFilter(defaults: defaults)
        let (initial, stream) = model.subscription()
        XCTAssertNil(initial)
        var changes = stream.makeAsyncIterator()
        // With no saved text, new node fields give no change. Thus the first change is the saved text.
        model.setFields(FilterFields(search: [:], lists: ["recent-tracks": ["track": ["not_host"]]]))
        model.save("-host:wavlake.com")
        let saved = await changes.next()
        XCTAssertEqual(saved??.text, "-host:wavlake.com")
        let fields = FilterFields(search: [:], lists: ["feeds/recent": ["feed": ["not_host"]]])
        model.setFields(fields)
        let updated = await changes.next()
        XCTAssertEqual(updated??.fields, fields)
        defaults.set("", forKey: SavedCatalogFilter.key)
        NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: defaults)
        let cleared = await changes.next()
        XCTAssertNotNil(cleared as Any?)
        XCTAssertNil(cleared!)
        XCTAssertEqual(model.text, "")
    }
}

extension SavedCatalogFilterTests {
    func testEmptyPlaylistSectionsKeepFilterNotes() {
        for state: FilterState in [.noRow, .partial(missing: ["role:"], note: "Partial note"),
                                   .tooManyExclusions(note: "Exclusions note")] {
            var data = libraryFixture()
            data.publicFilter = state
            data.curatorFilter = state
            let sections = PlaylistsSections(personal: PersonalPlaylists(), library: data, sort: .aToZ)
            XCTAssertEqual(sections.sections, [.yours, .curators, .publicList])
        }
        let empty = PlaylistsSections(personal: PersonalPlaylists(), library: libraryFixture(), sort: .aToZ)
        XCTAssertEqual(empty.sections, [.yours])
    }

    func testArtistNamesNoteRequiresCurrentArtistRequest() {
        let options = SearchPlanOptions(sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true)
        let state = FilterState.partial(missing: ["-host:"], note: "Partial note")
        let artist = SearchFields(text: "artist:a", cursor: 8, options: options)
        XCTAssertEqual(FilterStateText.artistNamesLine(state, isCurrentRequest: true, fields: artist), "Partial note")
        XCTAssertNil(FilterStateText.artistNamesLine(state, isCurrentRequest: false, fields: artist))
        for text in ["", "title:a"] {
            let fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
            XCTAssertNil(FilterStateText.artistNamesLine(state, isCurrentRequest: true, fields: fields))
        }
    }
}
