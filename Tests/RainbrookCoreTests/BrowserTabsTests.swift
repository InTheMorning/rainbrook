import XCTest
@testable import RainbrookCore

final class BrowserTabsTests: XCTestCase {
    func testTabSequence() {
        XCTAssertEqual(BrowserTabs.Tab.allCases, [.live, .library, .settings, .search])
    }

    func testStartsOnLive() {
        XCTAssertEqual(BrowserTabs().selected, .live)
    }

    func testSelectingDifferentTabChangesSelection() {
        var tabs = BrowserTabs()

        XCTAssertFalse(tabs.select(.library))
        XCTAssertEqual(tabs.selected, .library)
    }

    func testSelectingCurrentTabKeepsSelectionAndRequestsRoot() {
        var tabs = BrowserTabs()
        for tab in BrowserTabs.Tab.allCases {
            _ = tabs.select(tab)
            XCTAssertTrue(tabs.select(tab))
            XCTAssertEqual(tabs.selected, tab)
        }
    }
}
