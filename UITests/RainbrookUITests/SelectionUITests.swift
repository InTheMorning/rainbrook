import XCTest

/// Rainbrook ADR 0044 items 17 to 19: the selection of track rows.
final class SelectionUITests: XCTestCase {
    /// The setting **Show explicit content** is off, so the explicit track of the release is gray.
    func testAGrayTrackCannotBeSelected() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestExplicitTrack"]) else { return }
        openTracks(in: app)
        tapListMenuEntry("Select", in: app)
        checkSelection(in: app, gray: "Explicit Track 2", total: "11 tracks")
        app.buttons["Done"].firstMatch.tap()

        openRelease(in: app)
        startPageSelection(in: app)
        checkSelection(in: app, gray: "Explicit Track 2", total: "2 tracks")
    }

    func testAGrayEpisodeCannotBeSelectedOnTheSavedShowPage() throws {
        guard let app = try launchApp(extraArguments: Self.explicitEpisode) else { return }
        openShow(in: app)
        startPageSelection(in: app)
        checkSelection(in: app, gray: "Explicit Episode", total: "2 tracks")
    }

    func testATrackThatBecomesGrayLeavesTheSelectionOfLibraryTracks() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestExplicitTrack"]) else { return }
        setExplicitContent(true, in: app)
        openTracks(in: app)
        tapListMenuEntry("Select", in: app)
        selectAllAndHideExplicit(in: app, row: "Explicit Track 2", total: "12 tracks")
        XCTAssertTrue(app.staticTexts["11 tracks"].firstMatch.waitForExistence(timeout: 5), Self.leaves)
    }

    /// The page reads its data again after a change of the setting, and the selection ends.
    func testAChangeOfTheExplicitSettingEndsTheSelectionOfAReleasePage() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestExplicitTrack"]) else { return }
        setExplicitContent(true, in: app)
        app.tabBars.buttons["Library"].firstMatch.tap()
        openRelease(in: app)
        startPageSelection(in: app)
        selectAllAndHideExplicit(in: app, row: "Explicit Track 2", total: "3 tracks")
        XCTAssertTrue(app.buttons["Done"].firstMatch.waitForNonExistence(timeout: 5), Self.leaves)
    }

    func testAnEpisodeThatBecomesGrayLeavesTheSelectionOfTheSavedShowPage() throws {
        guard let app = try launchApp(extraArguments: Self.explicitEpisode) else { return }
        setExplicitContent(true, in: app)
        openShow(in: app)
        startPageSelection(in: app)
        selectAllAndHideExplicit(in: app, row: "Explicit Episode", total: "3 tracks")
        XCTAssertTrue(app.staticTexts["2 tracks"].firstMatch.waitForExistence(timeout: 5), Self.leaves)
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

    private static let explicitEpisode = ["-RainbrookUITestExplicitTrack", "-RainbrookUITestPodcasts"]
    private static let leaves = "Rainbrook ADR 0044 item 17: a row that becomes gray leaves the selection."

    private func openRelease(in app: XCUIApplication) {
        app.buttons["Releases"].firstMatch.tap()
        let release = track("One Explicit Track", in: app)
        XCTAssertTrue(release.waitForExistence(timeout: 10))
        scrollAboveMiniPlayer(release, in: app)
        release.tap()
        XCTAssertTrue(track("Explicit Track 2", in: app).waitForExistence(timeout: 10))
    }

    private func openShow(in app: XCUIApplication) {
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Podcasts"].firstMatch.tap()
        let show = track("Alpha Test Show", in: app)
        XCTAssertTrue(show.waitForExistence(timeout: 10))
        show.tap()
        XCTAssertTrue(track("Explicit Episode", in: app).waitForExistence(timeout: 10))
    }

    private func startPageSelection(in app: XCUIApplication) {
        app.navigationBars.buttons["More"].firstMatch.tap()
        let select = app.buttons["Select"].firstMatch
        XCTAssertTrue(select.waitForExistence(timeout: 5))
        select.tap()
    }

    private func setExplicitContent(_ isOn: Bool, in app: XCUIApplication) {
        app.tabBars.buttons["Settings"].firstMatch.tap()
        let toggle = app.switches["settingsRow-Show explicit content"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        scrollAboveMiniPlayer(toggle, in: app)
        // A tap in the center of the row touches the label, and the label does not change the setting.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        expectation(for: NSPredicate(format: "value == %@", isOn ? "1" : "0"), evaluatedWith: toggle)
        waitForExpectations(timeout: 5)
    }

    /// Selects each row, sets **Show explicit content** to off in Settings and goes back to the list.
    private func selectAllAndHideExplicit(in app: XCUIApplication, row title: String, total: String) {
        let selectAll = app.buttons["Select all"].firstMatch
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        selectAll.tap()
        XCTAssertTrue(app.staticTexts[total].firstMatch.waitForExistence(timeout: 5), "The test data has changed.")
        setExplicitContent(false, in: app)
        app.tabBars.buttons["Library"].firstMatch.tap()
        let row = track(title, in: app)
        for _ in 0..<4 where !row.waitForExistence(timeout: 2) { app.swipeUp(velocity: .slow) }
        XCTAssertEqual(row.value as? String, "Not available", "The track is not gray.")
        XCTAssertFalse(row.isSelected, Self.leaves)
    }

    private func openTracks(in app: XCUIApplication) {
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Tracks"].firstMatch.tap()
    }

    /// Taps the gray track and then **Select all**. `total` is the count of the tracks that are not gray.
    private func checkSelection(in app: XCUIApplication, gray title: String, total: String) {
        let message = "Rainbrook ADR 0044 item 17: a gray track cannot be selected."
        let gray = track(title, in: app)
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
