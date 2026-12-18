// A UI test that runs on Linux on an x86sim simulator. docs/runbooks/ui-tests.md gives the steps.
// The project of this folder has no app target. The test finds the app by its bundle identifier.
import XCTest

final class LibraryPlaylistsUITests: XCTestCase {
    func testPlaylistsSegmentIsSelected() throws {
        let app = XCUIApplication(bundleIdentifier: "org.musicindex.rainbrook")
        // UI check task 003: the app removes its stored data and keeps one test station, and each index read goes to a
        // reserved .invalid host. Thus each device and each run gives the same screens. The values are
        // UITestLaunchData.argument and UITestLaunchData.indexBase.
        app.launchArguments = [
            "-RainbrookUITestData", "-rainbrook.musicIndexAPIBase", "https://index.invalid",
            // The audit results change with the text size and the appearance, so the test fixes both.
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
        ]
        XCUIDevice.shared.appearance = .light
        // The audit measures contrast and hit areas from the pixels, so the baseline is valid only at the native 3x
        // scale. An x86sim device with the fidelity "fast" draws at 2x and gives other results (UI check task 003).
        let scale = XCUIScreen.main.screenshot().image.scale
        guard scale == 3 else {
            XCTFail("UI check task 003: the screen scale is \(scale), but the audit baseline needs 3. "
                + "Set the x86sim fidelity of the device to high with sim_fidelity, restart it, and run again.")
            return
        }
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Library"].firstMatch.waitForExistence(timeout: 10))
        try auditAccessibility(of: app, screen: "launch")
        let myStations = app.buttons["My Stations"].firstMatch
        XCTAssertTrue(myStations.waitForExistence(timeout: 10))
        myStations.tap()
        XCTAssertTrue(app.staticTexts["Test Station"].firstMatch.waitForExistence(timeout: 10))
        try auditAccessibility(of: app, screen: "live-my-stations")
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
