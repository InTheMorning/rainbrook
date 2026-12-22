import XCTest

final class CoverDisplayUITests: XCTestCase {
    func testAnimatedCoverInRowAndOnFirstQueryAfterReopen() throws {
        try checkAnimatedCover(argument: "-RainbrookUITestAnimatedCover")
    }

    func testAnimatedCopyInRowHeaderAndPlayer() throws {
        try checkAnimatedCover(argument: "-RainbrookUITestAnimatedCopy")
    }

    private func checkAnimatedCover(argument: String) throws {
        guard let app = try launchApp(extraArguments: [argument]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        app.buttons["Sort and View"].firstMatch.tap()
        app.buttons["Rows"].firstMatch.tap()

        let release = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Animated Cover")).firstMatch
        XCTAssertTrue(release.waitForExistence(timeout: 10))
        let artwork = app.buttons["animatedArtwork"].firstMatch
        XCTAssertTrue(artwork.waitForExistence(timeout: 5))
        XCTAssertTrue(release.frame.contains(CGPoint(x: artwork.frame.midX, y: artwork.frame.midY)))
        XCTAssertEqual(artwork.value as? String, "Playing")

        release.tap()
        XCTAssertTrue(app.staticTexts["Animated Cover"].firstMatch.waitForExistence(timeout: 10))
        let header = app.images["animatedArtwork"].firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        XCTAssertEqual(header.frame.width, 160, accuracy: 2)
        XCTAssertEqual(header.value as? String, "Playing")
        try auditAccessibility(of: app, screen: "animated-cover-release")

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(release.waitForExistence(timeout: 5))
        release.tap()
        XCTAssertTrue(app.staticTexts["Animated Cover"].firstMatch.exists)
        let reopenedArtwork = app.images.matching(identifier: "animatedArtwork").allElementsBoundByIndex
        XCTAssertTrue(reopenedArtwork.contains { abs($0.frame.width - 160) <= 2 })

        let play = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "Play", "miniPlaybackButton"))
            .firstMatch
        XCTAssertTrue(play.waitForExistence(timeout: 5))
        play.tap()
        app.buttons["Open the player"].firstMatch.tap()
        let playerArtwork = app.images.matching(identifier: "animatedArtwork")
        let largeArtwork = NSPredicate { _, _ in
            playerArtwork.allElementsBoundByIndex.contains { $0.frame.width > 160 && $0.value as? String == "Playing" }
        }
        let animation = XCTNSPredicateExpectation(predicate: largeArtwork, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [animation], timeout: 5), .completed)
    }
}
