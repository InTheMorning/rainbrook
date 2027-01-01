import XCTest
import UIKit

final class LibraryNewUITests: XCTestCase {
    private let releaseRowID = "new-row-release:a1a1a1a1-0000-4000-8000-000000000800"
    private let trackRowID = "new-row-track:a1a1a1a1-0000-4000-8000-000000000814"

    func testNewSegmentShowsRowsDotAndBadge() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestNewItems"]) else { return }
        let library = app.tabBars.buttons["Library"].firstMatch
        library.tap()

        let segment = app.buttons["New 2"].firstMatch
        let release = app.buttons[releaseRowID].firstMatch
        let track = app.buttons[trackRowID].firstMatch
        XCTAssertTrue(segment.waitForExistence(timeout: 10))
        XCTAssertTrue(segment.isSelected)
        XCTAssertLessThan(segment.frame.minX, app.buttons["Artists"].firstMatch.frame.minX)
        XCTAssertTrue(release.waitForExistence(timeout: 5))
        XCTAssertTrue(release.label.hasSuffix(", New"))
        XCTAssertTrue(track.exists)
        XCTAssertTrue(track.label.hasSuffix(", New"))
        let badge = library.value as? String ?? library.label
        XCTAssertTrue(badge.contains("2"), "The Library tab badge must show 2.")
        try auditAccessibility(of: app, screen: "library-new")

        track.tap()
        XCTAssertTrue(app.staticTexts["Test Release With New Track"].firstMatch.waitForExistence(timeout: 10))
        let pageTrack = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "New Test Track"))
            .matching(NSPredicate(format: "label ENDSWITH %@", "New")).firstMatch
        XCTAssertTrue(pageTrack.waitForExistence(timeout: 10))
        let screenshot = app.screenshot()
        XCTAssertTrue(hasBlueDot(in: screenshot.image, appFrame: app.frame, rowFrame: pageTrack.frame))
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "library-new-release-track"
        attachment.lifetime = .keepAlways
        add(attachment)
        try auditAccessibility(of: app, screen: "library-new-release-track")
        let more = app.navigationBars.buttons["More"].firstMatch
        more.tap()
        let follow = app.buttons["Follow"].firstMatch
        XCTAssertTrue(follow.waitForExistence(timeout: 5))
        follow.tap()
        more.tap()
        let following = app.buttons["Following"].firstMatch
        XCTAssertTrue(following.waitForExistence(timeout: 5))
        following.tap()
        more.tap()
        XCTAssertTrue(follow.waitForExistence(timeout: 5))
    }

    /// musicindex ADR 0155 R-NEW-1: with no New row, the Library opens Artists. The selection of the person stays.
    func testTheLibraryOpensArtistsWithNoNewRow() throws {
        guard let app = try launchApp() else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        let artists = app.buttons["Artists"].firstMatch
        XCTAssertTrue(artists.waitForExistence(timeout: 10))
        XCTAssertTrue(artists.isSelected)
        XCTAssertFalse(app.buttons["New"].firstMatch.isSelected)

        let releases = app.buttons["Releases"].firstMatch
        releases.tap()
        app.tabBars.buttons["Live"].firstMatch.tap()
        app.tabBars.buttons["Library"].firstMatch.tap()
        XCTAssertTrue(releases.waitForExistence(timeout: 10))
        XCTAssertTrue(releases.isSelected)
    }

    func testMarkAsHeardRemovesRowWithUndoPill() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestNewItems"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        let row = app.buttons[trackRowID].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
        let end = row.coordinate(withNormalizedOffset: CGVector(dx: 0.40, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: 250, thenHoldForDuration: 0.1)

        let markHeard = app.buttons.matching(identifier: "Mark as Heard")
        XCTAssertTrue(markHeard.firstMatch.waitForExistence(timeout: 5))
        XCTAssertEqual(markHeard.count, 1)
        for action in ["Remove from Library", "Download", "Play Next", "Add to Queue"] {
            XCTAssertFalse(app.buttons[action].firstMatch.exists)
        }
        markHeard.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Marked as heard"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(row.exists)
        app.buttons["Undo"].firstMatch.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        try auditAccessibility(of: app, screen: "library-new-after-undo")
    }

    func testLiveHasNoNewFromYourArtists() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestNewItems"]) else { return }
        app.tabBars.buttons["Live"].firstMatch.tap()
        let myStations = app.buttons["My Stations"].firstMatch
        XCTAssertTrue(myStations.waitForExistence(timeout: 10))
        myStations.tap()
        XCTAssertTrue(app.staticTexts["Test Station"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["New from your artists"].exists)
        try auditAccessibility(of: app, screen: "live-my-stations-new-items")
    }

    private func hasBlueDot(in image: UIImage, appFrame: CGRect, rowFrame: CGRect) -> Bool {
        guard let image = image.cgImage, appFrame.width > 0 else { return false }
        let scale = CGFloat(image.width) / appFrame.width
        let strip = CGRect(x: appFrame.width - 64, y: rowFrame.midY - appFrame.minY - 12, width: 64, height: 24)
        let pixels = strip.applying(CGAffineTransform(scaleX: scale, y: scale)).integral
        guard let strip = image.cropping(to: pixels),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: strip.width, height: strip.height,
                                      bitsPerComponent: 8, bytesPerRow: strip.width * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data else { return false }
        context.draw(strip, in: CGRect(x: 0, y: 0, width: strip.width, height: strip.height))
        let bytes = data.assumingMemoryBound(to: UInt8.self)
        var bluePixels = 0
        for index in stride(from: 0, to: strip.width * strip.height * 4, by: 4) {
            if bytes[index] < 24 && (119...145).contains(bytes[index + 1]) && bytes[index + 2] > 240 {
                bluePixels += 1
            }
        }
        return bluePixels >= 12
    }

}
