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

    func testRouteParametersKeepExistingQuery() {
        let fields = FilterFields(search: [:], lists: [
            "feeds/by-name": ["feed": ["not_host"]],
            "feeds/playlist-publishers": ["publisher": ["not_host"]]
        ])
        let filter = ListFilter(text: "-host:wavlake.com", fields: fields)
        let routes: [MusicIndexRoute] = [.feedsByName(artistKey: "Artist & label"), .playlistPublishers]
        for route in routes {
            let url = route.url(base: URL(string: "https://example.com")!, cursor: "next", filter: filter)
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            let params = listFilterParams(filter: filter, route: route.catalogRoute!, medium: nil)
            XCTAssertEqual(params.state, .full)
            XCTAssertFalse(params.params.isEmpty)
            for param in params.params { XCTAssertTrue(query.contains(URLQueryItem(name: param.name, value: param.value))) }
            XCTAssertTrue(query.contains(URLQueryItem(name: "cursor", value: "next")))
            if case .feedsByName = route {
                XCTAssertTrue(query.contains(URLQueryItem(name: "artist_key", value: "Artist & label")))
            } else { XCTAssertTrue(query.contains(URLQueryItem(name: "limit", value: "200"))) }
        }
    }

    private struct CatalogRow: Decodable, Sendable { let id: String }

    @MainActor
    func testClientReadsCapabilitiesAndKeepsFilterAcrossPages() async throws {
        let model = SavedCatalogFilter(defaults: UserDefaults(suiteName: "filter-client-\(UUID())")!)
        model.save("-host:wavlake.com")
        let capabilities = Data(#"{"list_filters":{"feeds/by-name":{"feed":["not_host"]}}}"#.utf8)
        let http = FakeMusicIndexHTTP([
            .init(status: 200, retryAfter: nil, body: capabilities),
            .init(status: 200, retryAfter: nil,
                  body: Data(#"{"data":[{"id":"one"}],"pagination":{"has_more":true,"cursor":"next"}}"#.utf8)),
            .init(status: 200, retryAfter: nil,
                  body: Data(#"{"data":[{"id":"two"}],"pagination":{"has_more":false}}"#.utf8)),
            .init(status: 200, retryAfter: nil,
                  body: Data(#"{"data":[],"pagination":{"has_more":false}}"#.utf8))
        ])
        let base = URL(string: "https://example.com")!
        let client = MusicIndexClient(http: http, base: base, savedFilter: model)
        let rows: [CatalogRow] = try await client.all(.feedsByName(artistKey: "artist"), now: 0)
        XCTAssertEqual(rows.map(\.id), ["one", "two"])
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.first?.absoluteString, nodeOptionsUrl(baseUrl: base.absoluteString))
        for url in urls.dropFirst() {
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            XCTAssertTrue(query.contains(URLQueryItem(name: "not_host", value: "wavlake.com")))
            XCTAssertTrue(query.contains(URLQueryItem(name: "artist_key", value: "artist")))
        }
        XCTAssertTrue(URLComponents(url: urls[2], resolvingAgainstBaseURL: false)!.queryItems!
            .contains(URLQueryItem(name: "cursor", value: "next")))
        let _: MusicIndexPage<CatalogRow> = try await client.page(.feedsByName(artistKey: "artist"), cursor: nil, now: 1)
        let last = await http.requestedURLs().last!
        XCTAssertTrue(URLComponents(url: last, resolvingAgainstBaseURL: false)!.queryItems!
            .contains(URLQueryItem(name: "not_host", value: "wavlake.com")))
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

    func testArtistPageClearedFilterHasNoNoteAfterFailedReload() {
        let route = MusicIndexRoute.feedsByName(artistKey: "artist")
        let filter = ListFilter(text: "-host:wavlake.com", fields: FilterFields(search: [:], lists: [:]))
        var state = CatalogFilterState(route: route, filter: filter)
        XCTAssertNotNil(state.line(for: filter))
        XCTAssertNil(state.line(for: nil))
        state = CatalogFilterState(route: route, filter: nil)
        XCTAssertEqual(state.state, .off)
        XCTAssertNil(state.line(for: nil))
    }

    func testFilterChangeWithFailedRequestLeavesNoPreviousRow() {
        let fields = FilterFields(search: [:], lists: [:])
        let first = ListFilter(text: "-host:wavlake.com", fields: fields)
        let second = ListFilter(text: "-host:example.com", fields: fields)
        var rows = CatalogRows<String>()
        rows.begin(filter: first)
        rows.finish(["first row"], filter: first)
        rows.begin(filter: first)
        XCTAssertEqual(rows.rows, ["first row"], "A reload with the same filter keeps its rows.")
        rows.begin(filter: second)
        XCTAssertEqual(rows.rows, [], "musicindex ADR 0128 R-QUERY-26 item 8: a new filter removes the previous rows.")
        rows.finish(["late first row"], filter: first)
        XCTAssertEqual(rows.rows, [], "A response to the previous filter does not change the rows.")
        rows.finish(["second row"], filter: second)
        XCTAssertEqual(rows.rows, ["second row"])
        rows.begin(filter: nil)
        XCTAssertEqual(rows.rows, [], "Clearing the filter is also a new filter.")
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
