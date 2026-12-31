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
        XCTAssertEqual(warning.warnings, savedFilterCheck(text: "-host:wavlake", language: "en").warnings)
        XCTAssertFalse(warning.warnings.isEmpty)
        for text in ["kind:playlist", "dataman"] {
            XCTAssertFalse(model.save(text).errors.isEmpty)
            XCTAssertEqual(model.text, "-host:wavlake")
            XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "-host:wavlake")
        }
        XCTAssertTrue(model.save("").errors.isEmpty)
        XCTAssertEqual(defaults.string(forKey: SavedCatalogFilter.key), "")
        XCTAssertEqual(model.filter.text, "")
    }

    /// musicindex ADR 0128 R-QUERY-25 item 8.
    @MainActor
    func testThePublicPlaylistsToggleStartsWithOnAndShowsOnlyWithAFilter() {
        let defaults = UserDefaults(suiteName: "saved-filter-\(UUID())")!
        let model = SavedCatalogFilter(defaults: defaults)
        XCTAssertTrue(model.appliesToPublicPlaylists)
        XCTAssertFalse(model.showsPublicPlaylistsToggle)
        model.save("-host:wavlake.com")
        XCTAssertTrue(model.showsPublicPlaylistsToggle)
        model.appliesToPublicPlaylists = false
        XCTAssertFalse(SavedCatalogFilter(defaults: defaults).appliesToPublicPlaylists)
        model.save("")
        XCTAssertFalse(model.showsPublicPlaylistsToggle)
        XCTAssertFalse(model.appliesToPublicPlaylists, "The value stays for the next filter.")
    }

    func testFilterStateText() {
        XCTAssertNil(FilterStateText.line(.off))
        XCTAssertNil(FilterStateText.line(.full))
        XCTAssertEqual(FilterStateText.line(.partial(missing: ["host:"], note: "Partial note")), "Partial note")
        XCTAssertEqual(FilterStateText.line(.tooManyExclusions(note: "Exclusions note")), "Exclusions note")
        XCTAssertEqual(FilterStateText.line(.noRow), "No result. The saved filter removes each row.")
    }

    @MainActor
    func testSubscriptionIncludesNodeAndDefaultsChanges() async {
        let defaults = UserDefaults(suiteName: "saved-filter-\(UUID())")!
        let model = SavedCatalogFilter(defaults: defaults)
        let (initial, stream) = model.subscription()
        XCTAssertEqual(initial.text, "")
        XCTAssertFalse(initial.showExplicit)
        var changes = stream.makeAsyncIterator()
        // With no saved text, new node fields give no change. Thus the first change is the saved text.
        model.setFields(FilterFields(search: [:], lists: ["recent-tracks": ["track": ["not_host"]]]))
        model.save("-host:wavlake.com")
        let saved = await changes.next()
        XCTAssertEqual(saved?.text, "-host:wavlake.com")
        let fields = FilterFields(search: [:], lists: ["feeds/recent": ["feed": ["not_host"]]])
        model.setFields(fields)
        let updated = await changes.next()
        XCTAssertEqual(updated?.fields, fields)
        defaults.set("", forKey: SavedCatalogFilter.key)
        NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: defaults)
        let cleared = await changes.next()
        XCTAssertEqual(cleared?.text, "")
        XCTAssertEqual(model.text, "")
    }
    @MainActor
    func testExplicitSettingPersistsAndGivesOneUpdateToEachSubscriber() async {
        let defaults = UserDefaults(suiteName: "saved-filter-\(UUID())")!
        let model = SavedCatalogFilter(defaults: defaults)
        XCTAssertFalse(model.showExplicit)
        XCTAssertFalse(model.filter.showExplicit)
        XCTAssertEqual(model.filter.text, "")
        let (_, first) = model.subscription()
        let (_, second) = model.subscription()

        model.showExplicit = true
        model.reload()
        model.showExplicit = true
        XCTAssertTrue(SavedCatalogFilter(defaults: defaults).showExplicit)
        defaults.set(false, forKey: SavedCatalogFilter.showExplicitKey)
        model.reload()
        XCTAssertFalse(model.showExplicit)
        for stream in [first, second] {
            var changes = stream.makeAsyncIterator()
            let enabled = await changes.next()
            let disabled = await changes.next()
            XCTAssertEqual(enabled?.showExplicit, true)
            XCTAssertEqual(disabled?.showExplicit, false)
        }
    }

    /// The browse tab Releases reads `feeds/by-name` with a name sort, also with no saved text.
    @MainActor
    func testEmptyFilterPublishesTheFieldsOfEachReleaseRoute() {
        let model = SavedCatalogFilter(defaults: UserDefaults(suiteName: "saved-filter-\(UUID())")!)
        for route in ["feeds/recent", "feeds/by-name"] {
            let fields = FilterFields(search: [:], lists: [route: ["feed": ["not_tracks"]]])
            model.setFields(fields)
            XCTAssertEqual(model.filter.fields, fields, route)
        }
        let none = FilterFields(search: [:], lists: [:])
        model.setFields(none)
        XCTAssertEqual(model.filter.fields, none)
    }

    @MainActor
    func testEmptyFilterPublishesOnlyRelevantCapabilityChanges() async {
        let defaults = UserDefaults(suiteName: "saved-filter-\(UUID())")!
        let model = SavedCatalogFilter(defaults: defaults)
        let (initial, stream) = model.subscription()
        let other = FilterFields(search: ["feed": ["not_host"]], lists: [:])
        let explicit = FilterFields(search: ["feed": ["not_host", "not_explicit"]], lists: [:])
        model.setFields(other)
        XCTAssertEqual(model.filter, initial)
        model.setFields(explicit)
        XCTAssertEqual(model.filter.fields, explicit)
        model.setFields(FilterFields(search: ["feed": ["not_explicit"]], lists: [:]))
        XCTAssertEqual(model.filter.fields, explicit)

        model.showExplicit = true
        let enabled = model.filter
        model.setFields(other)
        XCTAssertEqual(model.filter, enabled)
        model.setFields(explicit)
        XCTAssertEqual(model.filter, enabled)
        model.showExplicit = false

        var changes = stream.makeAsyncIterator()
        let capability = await changes.next()
        let show = await changes.next()
        let hide = await changes.next()
        XCTAssertEqual(capability?.fields, explicit)
        XCTAssertEqual(capability?.showExplicit, false)
        XCTAssertEqual(show, enabled)
        XCTAssertEqual(hide, model.filter)
    }

}

extension SavedCatalogFilterTests {
    func testArtistNamesNoteRequiresCurrentArtistRequest() {
        let options = SearchPlanOptions(sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true)
        let state = FilterState.partial(missing: ["-host:"], note: "Partial note")
        let artist = SearchFields(text: "artist:a", cursor: 8, options: options)
        XCTAssertEqual(FilterStateText.artistNamesLine(state, isCurrentRequest: true, fields: artist), "Partial note")
        XCTAssertNil(FilterStateText.artistNamesLine(state, isCurrentRequest: false, fields: artist))
        let release = SearchFields(text: "release:a", cursor: 9, options: options)
        XCTAssertEqual(FilterStateText.artistNamesLine(state, isCurrentRequest: true, fields: release), "Partial note")
        for text in ["", "title:a"] {
            let fields = SearchFields(text: text, cursor: text.utf16.count, options: options)
            XCTAssertNil(FilterStateText.artistNamesLine(state, isCurrentRequest: true, fields: fields))
        }
    }

    /// ADR 0042 item 12: the panel shows the failure of the current name request, and only that failure.
    func testNamesFailureRequiresTheCurrentFailedRequest() {
        let options = SearchPlanOptions(sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true)
        let failed = ListState.failed(text: "A crate text", failure: .transport)
        let text = "Names from Music Index did not load. The next change of the text tries again."
        let release = SearchFields(text: "release:zz", cursor: 10, options: options)
        XCTAssertEqual(FilterStateText.namesFailureLine(failed, isCurrentRequest: true, fields: release), text)
        XCTAssertNil(FilterStateText.namesFailureLine(failed, isCurrentRequest: false, fields: release))
        for state in [nil, .idle, .loading, .paused(untilMs: 1)] as [ListState?] {
            XCTAssertNil(FilterStateText.namesFailureLine(state, isCurrentRequest: true, fields: release))
        }
        let title = SearchFields(text: "title:a", cursor: 7, options: options)
        XCTAssertNil(FilterStateText.namesFailureLine(failed, isCurrentRequest: true, fields: title))
        // With no row and no error, the message alone gives the panel its content.
        XCTAssertTrue(release.rows.isEmpty)
        XCTAssertNil(release.error)
        XCTAssertFalse(release.panelHasContent(namesLine: nil))
        XCTAssertTrue(release.panelHasContent(namesLine: nil, namesFailure: text))
    }
}
