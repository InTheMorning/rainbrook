import XCTest

/// musicindex ADR 0164 R-EXPLICIT-3 items 4, 7, 8 and 10: a saved release with one explicit track, with the setting off.
/// The release is `UITestLaunchData.explicitRelease`. Its audio does not load, and the queue does not need audio.
final class ExplicitTrackUITests: XCTestCase {
    func testAnExplicitTrackDoesNotPlayOrDownloadWithTheSettingOff() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestExplicitTrack"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        let release = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "One Explicit Track")).firstMatch
        XCTAssertTrue(release.waitForExistence(timeout: 10))
        for _ in 0..<4 where !release.isHittable { app.swipeUp(velocity: .slow) }
        release.tap()

        let blocked = row(app, "Explicit Track 2")
        XCTAssertTrue(blocked.waitForExistence(timeout: 10), "musicindex ADR 0164 R-EXPLICIT-3 item 8: the row does not show.")
        XCTAssertEqual(blocked.value as? String, "Not available", "musicindex ADR 0148 R-UICHECK-8")
        XCTAssertNotEqual(row(app, "Clean Track 1").value as? String, "Not available")
        XCTAssertTrue(blocked.isEnabled, "musicindex ADR 0164 R-EXPLICIT-3 item 8: the row does not accept a tap.")
        try auditAccessibility(of: app, screen: "release-explicit-track")

        let state = app.buttons["releaseState"].firstMatch
        let height = state.frame.height
        checkLibraryButton(app)

        blocked.tap()
        let reason = app.staticTexts["Explicit content is off in Settings."].firstMatch
        XCTAssertTrue(reason.waitForExistence(timeout: 3), "musicindex ADR 0164 R-EXPLICIT-3 item 8: a tap shows no reason.")
        attach(app, "explicit-track-reason")
        XCTAssertTrue(reason.waitForNonExistence(timeout: 8))

        // Download All starts no job for the explicit track, so only its row keeps the state "In Library".
        for title in titles { XCTAssertTrue(row(app, title).label.contains("In Library"), row(app, title).label) }
        app.navigationBars.buttons["More"].firstMatch.tap()
        let download = app.buttons["Download All"].firstMatch
        XCTAssertTrue(download.waitForExistence(timeout: 5))
        download.tap()
        for title in ["Clean Track 1", "Clean Track 3"] {
            let changed = NSPredicate(format: "NOT label CONTAINS %@", "In Library")
            expectation(for: changed, evaluatedWith: row(app, title))
        }
        waitForExpectations(timeout: 10)
        XCTAssertTrue(blocked.label.contains("In Library"),
                      "musicindex ADR 0164 R-EXPLICIT-3 item 7: a download starts: \(blocked.label)")
        attach(app, "explicit-track-download-all")
        XCTAssertEqual(state.frame.height, height, accuracy: 0.5, "Rainbrook ADR 0044 item 16: the height of the row changes.")

        // Play of the page puts only the two other tracks in the queue.
        let play = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Play", "miniPlaybackButton"))
            .firstMatch
        play.tap()
        app.buttons["Open the player"].firstMatch.tap()
        let queueButton = app.buttons["queueButton"].firstMatch
        XCTAssertTrue(queueButton.waitForExistence(timeout: 10))
        queueButton.tap()
        let list = app.collectionViews["queueList"].firstMatch
        XCTAssertTrue(app.otherElements["queueCurrentRow"].firstMatch.staticTexts["Clean Track 1"].waitForExistence(timeout: 5))
        XCTAssertTrue(list.buttons.matching(starts("Clean Track 3")).firstMatch.exists)
        XCTAssertFalse(list.buttons.matching(starts("Explicit Track 2")).firstMatch.exists,
                       "musicindex ADR 0164 R-EXPLICIT-3 item 4: Play puts the explicit track in the queue.")
        attach(app, "explicit-track-queue")
    }

    /// musicindex ADR 0179 R-LIBRARY-7 items 1 and 3: a tap removes the release, and **Undo** puts it back.
    private func checkLibraryButton(_ app: XCUIApplication) {
        let button = app.buttons["releaseState"].firstMatch
        XCTAssertEqual(button.label, "In Library")
        button.tap()
        let undo = app.buttons["Undo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 3), "musicindex ADR 0179 R-LIBRARY-7 item 3: the tap shows no undo pill.")
        XCTAssertEqual(button.label, "Not in Library", "musicindex ADR 0179 R-LIBRARY-7 item 1: the tap does not remove.")
        attach(app, "release-state-removed")
        undo.tap()
        expectation(for: NSPredicate(format: "label == %@", "In Library"), evaluatedWith: button)
        waitForExpectations(timeout: 5)
    }

    private let titles = ["Clean Track 1", "Explicit Track 2", "Clean Track 3"]

    private func starts(_ title: String) -> NSPredicate { NSPredicate(format: "label CONTAINS %@", title) }

    private func row(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", title, "minutes")).firstMatch
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
