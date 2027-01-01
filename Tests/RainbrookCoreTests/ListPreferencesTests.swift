import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class ListPreferencesTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        suiteName = "ListPreferencesTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testEachListHasItsDefaultSortViewAndSortChoices() {
        let preferences = ListPreferences(defaults: defaults)
        for list in ListID.allCases {
            let expectedSorts: [ListSort] = list == .artists
                ? [.aToZ, .zToA, .newest, .oldest] : [.newest, .oldest, .aToZ, .zToA]
            let expectedView: ListView = list == .releases ? .tiles : .rows
            XCTAssertEqual(list.sorts, expectedSorts)
            XCTAssertEqual(preferences.sort(for: list), expectedSorts[0])
            XCTAssertEqual(preferences.view(for: list), expectedView)
        }
    }

    func testInvalidStoredValuesGiveDefaults() {
        let preferences = ListPreferences(defaults: defaults)
        for list in ListID.allCases {
            defaults.set("unsupported", forKey: "rainbrook.list.\(list.rawValue).sort")
            defaults.set("unsupported", forKey: "rainbrook.list.\(list.rawValue).view")
            XCTAssertEqual(preferences.sort(for: list), list.sorts[0])
            XCTAssertEqual(preferences.view(for: list), list.defaultView)
        }
    }

    func testEachListKeepsItsOwnSortAndViewAcrossInstances() {
        let preferences = ListPreferences(defaults: defaults)
        for list in ListID.allCases {
            for sort in list.sorts {
                preferences.setSort(sort, for: list)
                XCTAssertEqual(defaults.string(forKey: "rainbrook.list.\(list.rawValue).sort"), sort.rawValue)
                XCTAssertEqual(ListPreferences(defaults: defaults).sort(for: list), sort)
            }
            for view in ListView.allCases {
                preferences.setView(view, for: list)
                XCTAssertEqual(defaults.string(forKey: "rainbrook.list.\(list.rawValue).view"), view.rawValue)
                XCTAssertEqual(ListPreferences(defaults: defaults).view(for: list), view)
            }
        }
        preferences.setSort(.oldest, for: .artists)
        preferences.setView(.rows, for: .releases)
        XCTAssertEqual(preferences.sort(for: .tracks), .zToA)
        XCTAssertEqual(preferences.sort(for: .artists), .oldest)
        XCTAssertEqual(preferences.view(for: .tracks), .tiles)
        XCTAssertEqual(preferences.view(for: .releases), .rows)
    }

    func testListShowDefaultsAndPersistsAcrossInstances() {
        let preferences = ListPreferences(defaults: defaults)
        XCTAssertEqual(preferences.show(for: .releases), .allReleases)
        XCTAssertEqual(ListShow.allCases.map(\.rawValue), ["all", "downloadedOnly", "privateOnly"])
        for show in ListShow.allCases {
            preferences.setShow(show, for: .releases)
            XCTAssertEqual(defaults.string(forKey: "rainbrook.list.releases.show"), show.rawValue)
            XCTAssertEqual(ListPreferences(defaults: defaults).show(for: .releases), show)
        }
        defaults.set("unsupported", forKey: "rainbrook.list.releases.show")
        XCTAssertEqual(preferences.show(for: .releases), .allReleases)
    }

    func testOtherListsAlwaysShowAll() {
        let preferences = ListPreferences(defaults: defaults)
        for list in [ListID.artists, .tracks, .playlists] {
            XCTAssertEqual(preferences.show(for: list), .allReleases)
            preferences.setShow(.downloadedOnly, for: list)
            XCTAssertNil(defaults.string(forKey: "rainbrook.list.\(list.rawValue).show"))
            defaults.set(ListShow.privateFeedsOnly.rawValue, forKey: "rainbrook.list.\(list.rawValue).show")
            XCTAssertEqual(ListPreferences(defaults: defaults).show(for: list), .allReleases)
        }
    }

    func testViewKeyIsTheKeyOfTheStoredView() {
        ListPreferences(defaults: defaults).setView(.tiles, for: .releases)
        XCTAssertEqual(defaults.string(forKey: ListPreferences.viewKey(for: .releases)), ListView.tiles.rawValue)
        defaults.set(ListView.rows.rawValue, forKey: ListPreferences.viewKey(for: .releases))
        XCTAssertEqual(ListPreferences(defaults: defaults).view(for: .releases), .rows)
    }

    @MainActor
    func testPhoneSelectionsSurviveRestartAndInvalidBytesGiveDefaults() {
        let preferences = PhoneListPreferences(defaults: defaults)
        preferences.selectSort(.oldest, for: .browseReleases)
        preferences.selectLayout(.rows, for: .browseReleases)
        XCTAssertEqual(defaults.data(forKey: "rainbrook.lists.selections"), preferences.selections.write())
        XCTAssertEqual(PhoneListPreferences(defaults: defaults).selections, preferences.selections)

        defaults.set(Data("invalid".utf8), forKey: "rainbrook.lists.selections")
        let reset = PhoneListPreferences(defaults: defaults).selections
        XCTAssertEqual(reset.sort(list: .browseReleases), .newest)
        XCTAssertEqual(reset.layout(list: .browseReleases), .tiles)
    }

    @MainActor
    func testPhoneSelectionsAreIndependentOfOtherListsAndLibrary() {
        let preferences = PhoneListPreferences(defaults: defaults)
        let library = ListPreferences(defaults: defaults)
        library.setView(.rows, for: .releases)
        XCTAssertEqual(preferences.selections.layout(list: .browseReleases), .tiles)
        XCTAssertEqual(preferences.selections.layout(list: .browsePodcasts), .tiles)

        preferences.selectSort(.zToA, for: .singles)
        preferences.selectLayout(.tiles, for: .singles)
        preferences.selectLayout(.rows, for: .browsePodcasts)
        XCTAssertEqual(preferences.selections.sort(list: .singles), .zToA)
        XCTAssertEqual(preferences.selections.layout(list: .singles), .tiles)
        XCTAssertEqual(preferences.selections.sort(list: .albumsAndEps), .newest)
        XCTAssertEqual(preferences.selections.layout(list: .albumsAndEps), .rows)
        XCTAssertEqual(preferences.selections.layout(list: .browseReleases), .tiles)

        library.setView(.tiles, for: .releases)
        preferences.selectLayout(.rows, for: .browseReleases)
        XCTAssertEqual(library.view(for: .releases), .tiles)
    }
}
