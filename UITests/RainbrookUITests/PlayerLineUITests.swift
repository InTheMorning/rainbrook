import XCTest

/// musicindex ADR 0173 mechanical check 2: a tap on each line of a queue track opens its page.
/// The test release `UITestLaunchData.animatedRelease` has an index answer with one artist. Its audio does not load.
final class PlayerLineUITests: XCTestCase {
    func testTheArtistLineAndTheAlbumLineOpenTheirPages() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestAnimatedCover"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        let release = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Animated Cover")).firstMatch
        XCTAssertTrue(release.waitForExistence(timeout: 10))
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

        // The touch area of the artist line does not cover the title.
        artist.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: -14)).tap()
        XCTAssertFalse(artist.waitForNonExistence(timeout: 2), "A tap on the title opens a page.")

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

    private func attachShot(of app: XCUIApplication, name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
