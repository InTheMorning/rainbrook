// A UI test that runs on Linux on an x86sim simulator. docs/runbooks/ui-tests.md gives the steps.
// The project of this folder has no app target. The test finds the app by its bundle identifier.
import XCTest

final class LibraryPlaylistsUITests: XCTestCase {
    func testPlaylistsSegmentIsSelected() throws {
        let app = XCUIApplication(bundleIdentifier: "org.musicindex.rainbrook")
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Library"].firstMatch.waitForExistence(timeout: 10))
        try auditAccessibility(of: app, screen: "launch")
        app.tabBars.buttons["Library"].firstMatch.tap()
        let playlists = app.buttons["Playlists"].firstMatch
        XCTAssertTrue(playlists.waitForExistence(timeout: 10))
        playlists.tap()
        XCTAssertTrue(playlists.isSelected)
        try auditAccessibility(of: app, screen: "library-playlists")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "library-playlists"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
