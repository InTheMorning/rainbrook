import XCTest

/// musicindex ADR 0173 mechanical check 2: a tap on the title of the top bar and on each line opens its page.
/// The test release `UITestLaunchData.animatedRelease` has an index answer with one artist. Its audio does not load.
final class PlayerLineUITests: XCTestCase {
    func testTheArtistLineAndTheAlbumLineOpenTheirPages() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestAnimatedCover"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        let release = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Animated Cover")).firstMatch
        XCTAssertTrue(release.waitForExistence(timeout: 10))
        scrollAboveMiniPlayer(release, in: app)
        release.tap()
        let play = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Play", "miniPlaybackButton"))
            .firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 10))
        play.tap()

        app.buttons["Open the player"].firstMatch.tap()
        let artist = app.buttons["playerArtistLine"].firstMatch
        let album = app.buttons["playerAlbumLine"].firstMatch
        XCTAssertTrue(artist.waitForExistence(timeout: 10), "musicindex ADR 0173 R-PLAYERLINK-3: the artist line is no button.")
        XCTAssertTrue(album.waitForExistence(timeout: 10), "musicindex ADR 0173 R-PLAYERLINK-3: the album line is no button.")
        XCTAssertEqual(artist.label, "Test Artist")
        XCTAssertEqual(album.label, "Animated Cover")
        attachShot(of: app, name: "player-lines")
        try auditAccessibility(of: app, screen: "player-queue-track")

        // R-PLAYERLINK-5 and R-PLAYERLINK-6: the two titles open the release page.
        for (identifier, label) in [("playerBarTitle", "Animated Cover"), ("playerTitleLine", "Animated Track")] {
            let title = app.buttons[identifier].firstMatch
            XCTAssertTrue(title.exists, "musicindex ADR 0173 R-PLAYERLINK-3: \(identifier) is no button.")
            XCTAssertEqual(title.label, label)
            title.tap()
            XCTAssertTrue(title.waitForNonExistence(timeout: 5), "\(identifier) opens no page.")
            XCTAssertTrue(app.buttons["Shuffle"].firstMatch.waitForExistence(timeout: 10), "The page is no release page.")
            attachShot(of: app, name: "page-of-\(identifier)")
            app.buttons["Open the player"].firstMatch.tap()
            XCTAssertTrue(artist.waitForExistence(timeout: 10))
        }

        artist.tap()
        XCTAssertTrue(artist.waitForNonExistence(timeout: 5), "The player stays open.")
        XCTAssertTrue(app.staticTexts["Test Artist"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Artist"].firstMatch.exists, "The page is no artist page.")
        attachShot(of: app, name: "page-of-artist-line")

        // The album line starts on the artist page, so the release page is a new page.
        app.buttons["Open the player"].firstMatch.tap()
        XCTAssertTrue(album.waitForExistence(timeout: 10))
        album.tap()
        XCTAssertTrue(album.waitForNonExistence(timeout: 5), "The player stays open.")
        XCTAssertTrue(app.staticTexts["Animated Cover"].firstMatch.waitForExistence(timeout: 10), "The page is no release page.")
        attachShot(of: app, name: "page-of-album-line")
    }

    /// R-PLAYERLINK-7: the third line and the artist line of an episode open the show page.
    func testTheLinesOfAnEpisodeOpenTheirPages() throws {
        guard let app = try launchApp() else { return }
        app.tabBars.buttons["Search"].firstMatch.tap()
        let field = app.textFields["Search"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("homegrown\n")
        let show = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Show")).firstMatch
        XCTAssertTrue(show.waitForExistence(timeout: 10))
        show.tap()
        let episode = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Sep 14, 2023, 10 minutes")).firstMatch
        XCTAssertTrue(episode.waitForExistence(timeout: 10))
        episode.tap()

        let labels = ["playerBarTitle": "Homegrown Test Show", "playerTitleLine": "Homegrown Test Episode",
                      "playerArtistLine": "Test Host", "playerAlbumLine": "Homegrown Test Show"]
        for identifier in ["playerAlbumLine", "playerArtistLine", "playerTitleLine", "playerBarTitle"] {
            app.buttons["Open the player"].firstMatch.tap()
            let line = app.buttons[identifier].firstMatch
            XCTAssertTrue(line.waitForExistence(timeout: 10), "musicindex ADR 0173 R-PLAYERLINK-3: \(identifier) is no button.")
            XCTAssertEqual(line.label, labels[identifier])
            if identifier == "playerAlbumLine" { attachShot(of: app, name: "player-lines-episode") }
            line.tap()
            XCTAssertTrue(line.waitForNonExistence(timeout: 5), "\(identifier) opens no page.")
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 episode")).firstMatch
                              .waitForExistence(timeout: 10), "\(identifier) opens no show page.")
        }
    }

    private func attachShot(of app: XCUIApplication, name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
