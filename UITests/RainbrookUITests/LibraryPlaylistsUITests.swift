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
        // The audit results change with the text size, the appearance and Reduce Transparency. The app gives the
        // values that it reads as its window identifier, and the test stops when one is not the baseline value. The
        // strings are UITestLaunchData.stateIdentifierPrefix and UITestLaunchData.expectedStateIdentifier.
        let stateWindow = app.windows
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "rainbrook-ui-test-state")).firstMatch
        guard stateWindow.waitForExistence(timeout: 10) else {
            XCTFail("UI check task 003: the app gave no device state. Use a debug build of the app.")
            return
        }
        let expectedState = "rainbrook-ui-test-state size=UICTContentSizeCategoryL appearance=light reduceTransparency=off"
        guard stateWindow.identifier == expectedState else {
            XCTFail("UI check task 003: the device state is '\(stateWindow.identifier)', but the audit baseline needs "
                + "'\(expectedState)'. For Reduce Transparency, apply the x86sim fidelity high with sim_fidelity "
                + "while the device operates, and run again.")
            return
        }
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
        try checkReleaseTiles(app)
        try checkPrivateReleaseReverse(app)
        try checkSearchSharesTheReleasesView(app)
        try checkPodcastSearch(app)
    }

    /// musicindex ADR 0149: the scope Podcasts, its section in All, the show and episode pages, the scope row that
    /// scrolls sideways (R-PODSEARCH-1 item 7) and a node with no group podcast (R-PODSEARCH-2). With the test data,
    /// the app answers the search from fixed data (UITestIndexHTTP): "homegrown" finds one show and one episode, and
    /// "nopodcast" gives 404 on the podcast path.
    private func checkPodcastSearch(_ app: XCUIApplication) throws {
        let field = app.textFields["Search"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        let erase = String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20)
        field.typeText(erase + "homegrown\n")
        let segment = app.buttons["Podcasts, 2 results"].firstMatch
        XCTAssertTrue(segment.waitForExistence(timeout: 10), "R-PODSEARCH-1 item 1: Search has no segment Podcasts.")
        XCTAssertTrue(app.staticTexts["Podcasts"].firstMatch.exists, "R-PODSEARCH-1 item 3: All has no section Podcasts.")
        let show = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Show")).firstMatch
        let episode = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Episode")).firstMatch
        XCTAssertTrue(show.waitForExistence(timeout: 10))
        XCTAssertTrue(episode.exists)
        // The audit gave other issues while the keyboard went away, so it waits until no keyboard shows.
        expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: app.keyboards)
        waitForExpectations(timeout: 10)
        try auditAccessibility(of: app, screen: "search-all-podcasts")
        // R-PODSEARCH-1 item 8: at the row start, segments are out of view at the end edge, so that edge fades.
        let row = app.scrollViews.matching(NSPredicate(format: "identifier BEGINSWITH %@", "segment-row")).firstMatch
        XCTAssertTrue(row.exists, "R-PODSEARCH-1 item 8: the scope row gave no fade state.")
        XCTAssertEqual(row.identifier, "segment-row fade-start=false fade-end=true",
                       "R-PODSEARCH-1 item 8: at the row start, the end edge must fade.")
        attach(app, "search-scope-row-start")
        // R-PODSEARCH-1 item 5: a show opens its page in the group podcast.
        show.tap()
        let showFooter = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 episode")).firstMatch
        XCTAssertTrue(showFooter.waitForExistence(timeout: 10), "R-PODSEARCH-1 item 5: the show page did not open.")
        try auditAccessibility(of: app, screen: "podcast-show")
        app.navigationBars.buttons.firstMatch.tap()
        // R-PODSEARCH-1 item 7: the row moves the selected segment into view, and the label is not cut.
        segment.tap()
        XCTAssertTrue(segment.isSelected)
        let endFade = NSPredicate(format: "identifier ENDSWITH %@", "fade-end=false")
        expectation(for: endFade, evaluatedWith: row)
        waitForExpectations(timeout: 5)
        // The row clips a segment at its own edge, so the test compares the segment with the row, not the window.
        XCTAssertGreaterThanOrEqual(segment.frame.minX, row.frame.minX - 0.5, "R-PODSEARCH-1 item 7: Podcasts is cut.")
        XCTAssertLessThanOrEqual(segment.frame.maxX, row.frame.maxX + 0.5, "R-PODSEARCH-1 item 7: Podcasts is cut.")
        try auditAccessibility(of: app, screen: "search-podcasts")
        attach(app, "search-scope-row-end")
        episode.tap()
        let episodeRow = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Episode")).firstMatch
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 episode")).firstMatch
                          .waitForExistence(timeout: 10), "R-PODSEARCH-1 item 5: the episode page did not open.")
        XCTAssertTrue(episodeRow.exists)
        try auditAccessibility(of: app, screen: "podcast-episode")
        attach(app, "podcast-episode-footer")
        app.navigationBars.buttons.firstMatch.tap()
        // R-PODSEARCH-2 item 1: a 404 answer removes the segment and the section.
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(erase + "nopodcast\n")
        // The scope buttons have the names of R-QUERY-9, for example "Releases, 0 results".
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Releases,")).firstMatch
                          .waitForExistence(timeout: 10))
        let gone = NSPredicate(format: "exists == false")
        expectation(for: gone, evaluatedWith: app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Podcasts")).firstMatch)
        waitForExpectations(timeout: 10)
        XCTAssertFalse(app.staticTexts["Podcasts"].exists, "R-PODSEARCH-2 item 1: the section Podcasts shows after a 404.")
    }

    /// ADR 0048 item 35: from 8 tracks, a private release page has Reverse in **More**, and Reverse shows the last
    /// track first. The test data has a private release with 8 tracks (UITestLaunchData.privateRelease).
    private func checkPrivateReleaseReverse(_ app: XCUIApplication) throws {
        let release = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Private Test Release")).firstMatch
        XCTAssertTrue(release.waitForExistence(timeout: 10), "The test data has no private release.")
        release.tap()
        // The list makes no row below the screen, so the test reads the top track row.
        let tracks = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Private Track "))
        func topTrack() -> String {
            tracks.allElementsBoundByIndex.min { $0.frame.minY < $1.frame.minY }?.label ?? ""
        }
        XCTAssertTrue(tracks.firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(topTrack().contains("Private Track 1,"), "The private release page must start in track order.")
        app.navigationBars.buttons["More"].firstMatch.tap()
        let reverse = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reverse")).firstMatch
        XCTAssertTrue(reverse.waitForExistence(timeout: 5), "ADR 0048 item 35: More has no Reverse from 8 tracks.")
        XCTAssertEqual(reverse.label, "Reverse, now Track Order")
        reverse.tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: reverse)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(topTrack().contains("Private Track 8,"), "ADR 0048 item 35: Reverse must show the last track first.")
        attach(app, "private-release-reversed")
        app.navigationBars.buttons.firstMatch.tap()
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// ADR 0050 item 9, the operator choice of 2026-12-18: the **Releases** browse tab of Search has the view menu, and
    /// it shares the stored view with the Library **Releases**. A result list has no view menu.
    private func checkSearchSharesTheReleasesView(_ app: XCUIApplication) throws {
        // The Library Releases shows tiles (the test data), so the Search Releases shows tiles too.
        app.tabBars.buttons["Search"].firstMatch.tap()
        let viewMenu = app.buttons["View"].firstMatch
        XCTAssertTrue(viewMenu.waitForExistence(timeout: 10), "ADR 0050 item 9: the Releases browse tab has no View menu.")
        XCTAssertEqual(viewMenu.value as? String, "Tiles", "ADR 0050 item 9: Search does not show the view of Library.")
        try auditAccessibility(of: app, screen: "search-releases")
        // A change in Search shows in Library.
        viewMenu.tap()
        let rows = app.buttons["Rows"].firstMatch
        XCTAssertTrue(rows.waitForExistence(timeout: 5))
        rows.tap()
        XCTAssertEqual(viewMenu.value as? String, "Rows")
        app.tabBars.buttons["Library"].firstMatch.tap()
        let wide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Wide Cover,")).firstMatch
        XCTAssertTrue(wide.waitForExistence(timeout: 10))
        XCTAssertGreaterThan(wide.frame.width, app.windows.firstMatch.frame.width / 2,
                             "ADR 0050 item 9: the Rows of Search did not change the Library Releases to rows.")
        // A result list stays rows and has no View menu.
        app.tabBars.buttons["Search"].firstMatch.tap()
        let field = app.textFields["Search"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("test")
        XCTAssertTrue(app.buttons["Sort"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["View"].exists, "ADR 0050 item 9: a result list has rows only.")
    }

    /// Tile task 001: the test data has a release with a wide cover and one with a tall cover, and **Releases** shows
    /// tiles. Each tile keeps the width of its column, and the cover stays square. The audit does not examine the
    /// layout, so this check is the guard.
    private func checkReleaseTiles(_ app: XCUIApplication) throws {
        app.buttons["Releases"].firstMatch.tap()
        let wide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Wide Cover,")).firstMatch
        let tall = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tall Cover,")).firstMatch
        XCTAssertTrue(wide.waitForExistence(timeout: 10))
        XCTAssertTrue(tall.waitForExistence(timeout: 10))
        try auditAccessibility(of: app, screen: "library-releases")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "library-release-tiles"
        attachment.lifetime = .keepAlways
        add(attachment)
        let left = wide.frame
        let right = tall.frame
        let message = "Tile task 001: a tile of the grid is not in its column. Wide cover \(left), tall cover \(right). "
            + "BrowserArtwork must put the cover over a square box (Rainbrook/BrowserPages.swift)."
        // The two tiles have the width of one of two equal columns. The private test release can come between them in
        // the sort, so the test does not examine their row.
        XCTAssertEqual(left.width, right.width, accuracy: 1, message)
        XCTAssertLessThanOrEqual(left.width, app.windows.firstMatch.frame.width / 2, message)
        // The texts of the two tiles have the same lines. Thus the same height tells that the two covers have the
        // same height, and with the same width, that the wide cover and the tall cover have the same box.
        XCTAssertEqual(left.height, right.height, accuracy: 1, message)
        XCTAssertGreaterThan(left.height, left.width, message)
    }
}
