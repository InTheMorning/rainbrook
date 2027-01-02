import XCTest

/// Rainbrook ADR 0044 items 17 to 19: the selection of track rows.
final class SelectionUITests: XCTestCase {
    /// The setting **Show explicit content** is off, so the explicit track of the release is gray.
    func testAGrayTrackCannotBeSelected() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestExplicitTrack"]) else { return }
        openTracks(in: app)
        tapListMenuEntry("Select", in: app)
        checkSelection(in: app, total: "11 tracks")
        app.buttons["Done"].firstMatch.tap()

        app.buttons["Releases"].firstMatch.tap()
        let release = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "One Explicit Track")).firstMatch
        XCTAssertTrue(release.waitForExistence(timeout: 10))
        scrollAboveMiniPlayer(release, in: app)
        release.tap()
        XCTAssertTrue(track("Explicit Track 2", in: app).waitForExistence(timeout: 10))
        app.navigationBars.buttons["More"].firstMatch.tap()
        let select = app.buttons["Select"].firstMatch
        XCTAssertTrue(select.waitForExistence(timeout: 5))
        select.tap()
        checkSelection(in: app, total: "2 tracks")
    }

    /// The refresh of the private feed replaces its 8 tracks with one new track.
    func testATrackThatLeavesTheLibraryLeavesTheSelection() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestPrivateFeedUpdate"]) else { return }
        openTracks(in: app)
        tapListMenuEntry("Select", in: app)
        let selectAll = app.buttons["Select all"].firstMatch
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        selectAll.tap()
        XCTAssertTrue(app.staticTexts["9 tracks"].firstMatch.waitForExistence(timeout: 5), "The test data has changed.")

        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10) || app.state == .runningBackgroundSuspended)
        app.activate()
        XCTAssertTrue(track("New Private Track", in: app).waitForExistence(timeout: 15), "The feed did not refresh.")
        XCTAssertTrue(app.staticTexts["1 track"].firstMatch.waitForExistence(timeout: 5),
                      "Rainbrook ADR 0044 item 17: the selection counts tracks that the list does not show.")
    }

    private func openTracks(in app: XCUIApplication) {
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Tracks"].firstMatch.tap()
    }

    /// Taps the gray track and then **Select all**. `total` is the count of the tracks that are not gray.
    private func checkSelection(in app: XCUIApplication, total: String) {
        let message = "Rainbrook ADR 0044 item 17: a gray track cannot be selected."
        let gray = track("Explicit Track 2", in: app)
        XCTAssertTrue(app.staticTexts["0 tracks"].firstMatch.waitForExistence(timeout: 5))
        // The list makes no row below the screen.
        for _ in 0..<4 where !gray.exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(gray.exists, "The test data has no gray track.")
        scrollAboveMiniPlayer(gray, in: app)
        XCTAssertEqual(gray.value as? String, "Not available", "The track is not gray.")
        gray.tap()
        XCTAssertFalse(gray.isSelected, message)
        XCTAssertTrue(app.staticTexts["0 tracks"].firstMatch.exists, message)
        app.buttons["Select all"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[total].firstMatch.waitForExistence(timeout: 5), message)
        XCTAssertFalse(gray.isSelected, message)
    }

    private func track(_ title: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
    }
}
