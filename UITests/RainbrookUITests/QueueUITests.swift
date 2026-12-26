import XCTest

/// musicindex ADR 0170 check 6: a tap in each section of the queue screen, and the menu of a row.
/// The private test release has 8 tracks (UITestLaunchData.privateRelease). Its audio does not load, and the queue
/// does not need audio.
final class QueueUITests: XCTestCase {
    func testATapInEachSectionPlaysTheRowAndTheRowsHaveTheirActions() throws {
        guard let app = try launchApp() else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        let release = button(app, "Private Test Release")
        XCTAssertTrue(release.waitForExistence(timeout: 10), "The test data has no private release.")
        release.tap()

        let first = button(app, "Private Track 1,")
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        first.tap()
        // Up Next gets tracks 2 and 3 from the release page.
        for title in ["Private Track 2,", "Private Track 3,"] {
            slideRight(button(app, title))
            let add = app.buttons["Add to Queue"].firstMatch
            XCTAssertTrue(add.waitForExistence(timeout: 5))
            add.tap()
        }
        app.buttons["Open the player"].firstMatch.tap()
        let queueButton = app.buttons["queueButton"].firstMatch
        XCTAssertTrue(queueButton.waitForExistence(timeout: 10))
        queueButton.tap()
        checkCurrent(app, "Private Track 1")
        attach(app, "queue-start")

        // Playing from: the third row after track 1 is track 4. Up Next keeps tracks 2 and 3.
        let context = button(app, "Private Track 4,")
        XCTAssertTrue(context.waitForExistence(timeout: 5))
        context.tap()
        checkCurrent(app, "Private Track 4")
        checkUpNext(app, ["Private Track 2", "Private Track 3"])
        attach(app, "queue-tap-playing-from")

        // Up Next: the second row leaves, and the first row stays.
        app.buttons.matching(rowPredicate("Private Track 3,")).firstMatch.tap()
        checkCurrent(app, "Private Track 3")
        checkUpNext(app, ["Private Track 2"])
        attach(app, "queue-tap-up-next")

        let contextRow = button(app, "Private Track 5,")
        checkActions(app, row: contextRow, shot: "playing-from")

        // History: track 1 is there. Playing from still starts at track 5, and Up Next does not change.
        let history = button(app, "Private Track 1,")
        for _ in 0..<4 where !(history.exists && history.isHittable) { app.swipeUp() }
        XCTAssertTrue(history.isHittable, "History shows no Private Track 1.")
        checkActions(app, row: history, shot: "history")
        history.tap()
        for _ in 0..<4 { app.swipeDown(velocity: .slow); if app.otherElements["queueCurrentRow"].firstMatch.isHittable { break } }
        checkCurrent(app, "Private Track 1")
        checkUpNext(app, ["Private Track 2"])
        // The pages below the sheet also have track rows, so only a row that a tap can reach counts. The first one below
        // Up Next is the first row of Playing from.
        let upNextEnd = app.images.matching(identifier: "Reorder").firstMatch.frame.maxY
        let nextRow = app.buttons.matching(rowPredicate("Private Track")).allElementsBoundByIndex
            .filter { $0.frame.minY > upNextEnd && $0.isHittable }.min { $0.frame.minY < $1.frame.minY }
        XCTAssertEqual(nextRow?.label.hasPrefix("Private Track 5,"), true,
                       "musicindex ADR 0170 R-QUEUEROW-1 item 2: Playing from starts at \(nextRow?.label ?? "no row").")
        attach(app, "queue-tap-history")
        // The types dynamicType and textClipped do not finish in the time limit of XCTest on an x86sim device
        // (2026-12-26). A shot at the largest text size replaces them (docs/runbooks/ui-tests.md).
        try auditAccessibility(of: app, screen: "queue",
                               types: [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .trait])
    }

    private func rowPredicate(_ title: String) -> NSPredicate { NSPredicate(format: "label BEGINSWITH %@", title) }

    private func button(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.buttons.matching(rowPredicate(title)).firstMatch
    }

    private func checkCurrent(_ app: XCUIApplication, _ title: String) {
        let row = app.otherElements["queueCurrentRow"].firstMatch
        XCTAssertTrue(row.staticTexts[title].firstMatch.waitForExistence(timeout: 5),
                      "musicindex ADR 0170 R-QUEUEROW-1: the current item is not \(title).")
    }

    /// Only a row of Up Next has a drag handle.
    private func checkUpNext(_ app: XCUIApplication, _ titles: [String]) {
        let handles = app.images.matching(identifier: "Reorder").allElementsBoundByIndex.map(\.frame.midY).sorted()
        XCTAssertEqual(handles.count, titles.count, "musicindex ADR 0170 R-QUEUEROW-1 item 2: Up Next is not \(titles).")
        for (middle, title) in zip(handles, titles) {
            let row = app.buttons.matching(rowPredicate(title + ",")).allElementsBoundByIndex
                .first { $0.frame.minY < middle && middle < $0.frame.maxY }
            XCTAssertNotNil(row, "musicindex ADR 0170 R-QUEUEROW-1 item 2: Up Next has no \(title) in its place.")
        }
    }

    /// The slide to the right shows Play Next and Add to Queue, and More shows the menu of a list row.
    private func checkActions(_ app: XCUIApplication, row: XCUIElement, shot: String) {
        slideRight(row)
        XCTAssertTrue(app.buttons["Play Next"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Add to Queue"].firstMatch.isHittable)
        attach(app, "queue-slide-\(shot)")
        slideLeft(row)

        let middle = row.frame.midY
        let more = app.buttons.matching(identifier: "More").allElementsBoundByIndex
            .first { abs($0.frame.midY - middle) < 12 }
        guard let more else { return XCTFail("musicindex ADR 0170 R-QUEUEROW-2 item 1: the row has no More.") }
        more.tap()
        XCTAssertTrue(app.buttons["Add to Playlist…"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Play Next"].firstMatch.exists)
        XCTAssertTrue(app.buttons["Remove from Library"].firstMatch.exists)
        XCTAssertFalse(app.buttons["Remove"].exists, "musicindex ADR 0170 R-QUEUEROW-3 item 1")
        attach(app, "queue-menu-\(shot)")
        let cancel = app.buttons["Cancel"].firstMatch
        for _ in 0..<2 where !cancel.isHittable { app.swipeUp() }
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
    }

    private func slideRight(_ row: XCUIElement) { slide(row, from: 0.2, to: 0.7) }
    private func slideLeft(_ row: XCUIElement) { slide(row, from: 0.8, to: 0.3) }

    private func slide(_ row: XCUIElement, from: CGFloat, to: CGFloat) {
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: row.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.5)),
                   withVelocity: 250, thenHoldForDuration: 0.1)
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
