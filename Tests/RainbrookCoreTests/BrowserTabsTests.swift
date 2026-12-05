import XCTest
@testable import RainbrookCore

final class BrowserTabsTests: XCTestCase {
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
        _ = tabs.select(.search)

        XCTAssertTrue(tabs.select(.search))
        XCTAssertEqual(tabs.selected, .search)
    }
}
