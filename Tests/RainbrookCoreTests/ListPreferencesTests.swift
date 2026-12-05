import Foundation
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
            let expectedView: ListView = list == .artists || list == .tracks ? .rows : .tiles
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
}
