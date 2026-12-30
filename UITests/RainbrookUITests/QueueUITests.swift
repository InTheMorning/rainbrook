import XCTest

/// musicindex ADR 0170 check 6: a tap in each section of the queue screen, and the menu of a row.
/// musicindex ADR 0171 check 6: the parts of a row, and Select mode.
/// The private test release has 8 tracks (UITestLaunchData.privateRelease). Its audio does not load, and the queue
/// does not need audio.
final class QueueUITests: XCTestCase {
    func testATapInEachSectionPlaysTheRowAndTheRowsHaveTheirActions() throws {
        guard let app = try launchApp() else { return }
        openQueue(app)
        checkCurrent(app, "Private Track 1")
        attach(app, "queue-start")

        // Next from: the third row after track 1 is track 4. Queue keeps tracks 2 and 3.
        let context = button(app, "Private Track 4,")
        XCTAssertTrue(context.waitForExistence(timeout: 5))
        context.tap()
        checkCurrent(app, "Private Track 4")
        checkUpNext(app, ["Private Track 2", "Private Track 3"])
        attach(app, "queue-tap-next-from")

        // Queue: the second row leaves, and the first row stays.
        app.buttons.matching(rowPredicate("Private Track 3,")).firstMatch.tap()
        checkCurrent(app, "Private Track 3")
        checkUpNext(app, ["Private Track 2"])
        attach(app, "queue-tap-queue")

        let contextRow = button(app, "Private Track 5,")
        checkActions(app, row: contextRow, in: queueList(app), shot: "next-from")

        // History has its own sheet, with track 1 in it. Next from still starts at track 5, and Queue does not change.
        XCTAssertFalse(queueList(app).buttons.matching(rowPredicate("Private Track 1,")).firstMatch.exists,
                       "ADR 0034 §The tool bar of the queue screen item 4: the list shows the history.")
        app.buttons["queueHistoryButton"].firstMatch.tap()
        let historyList = app.collectionViews["queueHistoryList"].firstMatch
        let history = historyList.buttons.matching(rowPredicate("Private Track 1,")).firstMatch
        XCTAssertTrue(history.waitForExistence(timeout: 5), "History shows no Private Track 1.")
        checkActions(app, row: history, in: historyList, shot: "history")
        history.tap()
        app.navigationBars["History"].buttons["Done"].firstMatch.tap()
        XCTAssertTrue(historyList.waitForNonExistence(timeout: 5))
        checkCurrent(app, "Private Track 1")
        checkUpNext(app, ["Private Track 2"])
        // The pages below the sheet also have track rows, so only a row that a tap can reach counts. The first one below
        // Queue is the first row of Next from.
        let queueEnd = app.images.matching(identifier: "Reorder").firstMatch.frame.maxY
        let nextRow = app.buttons.matching(rowPredicate("Private Track")).allElementsBoundByIndex
            .filter { $0.frame.minY > queueEnd && $0.isHittable }.min { $0.frame.minY < $1.frame.minY }
        XCTAssertEqual(nextRow?.label.hasPrefix("Private Track 5,"), true,
                       "musicindex ADR 0170 R-QUEUEROW-1 item 2: Next from starts at \(nextRow?.label ?? "no row").")
        attach(app, "queue-tap-history")
        // The types dynamicType and textClipped do not finish in the time limit of XCTest on an x86sim device
        // (2026-12-26). A shot at the largest text size replaces them (docs/runbooks/ui-tests.md).
        try auditAccessibility(of: app, screen: "queue",
                               types: [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .trait])
    }

    func testSelectModeRemovesOnlyTheRowsOfQueueAndDoesNotPlay() throws {
        guard let app = try launchApp() else { return }
        openQueue(app)
        let list = queueList(app)
        // Track 6 leaves two rows in Next from, so the rows of the two sections show without a scroll.
        // The list has no current row to find it by after a scroll.
        var context: XCUIElement? { app.buttons.matching(rowPredicate("Private Track 6,")).allElementsBoundByIndex.first(where: \.isHittable) }
        for _ in 0..<4 where context == nil { app.swipeUp(velocity: .slow) }
        try XCTUnwrap(context).tap()
        for _ in 0..<4 where !app.otherElements["queueCurrentRow"].firstMatch.isHittable { app.swipeDown(velocity: .slow) }
        checkCurrent(app, "Private Track 6")
        checkUpNext(app, ["Private Track 2", "Private Track 3"])
        checkRowParts(list)

        app.buttons["Select"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Cancel"].firstMatch.waitForExistence(timeout: 5))
        for name in ["More", "Clear"] {
            XCTAssertEqual(list.buttons.matching(identifier: name).count, 0,
                           "musicindex ADR 0171 R-QUEUESELECT-1 item 5: Select mode shows \(name).")
        }
        XCTAssertEqual(list.images.matching(identifier: "Reorder").count, 0,
                       "musicindex ADR 0171 R-QUEUESELECT-1 item 5: Select mode shows the handle.")
        XCTAssertFalse(app.buttons["queueHistoryButton"].exists,
                       "ADR 0034 §The tool bar of the queue screen: Select mode shows the tools.")
        let remove = app.buttons["queueSelectionRemove"].firstMatch
        let actions = app.buttons["Actions"].firstMatch
        XCTAssertFalse(remove.isEnabled)
        XCTAssertFalse(actions.isEnabled)

        // The first row is one of Next from. Remove is not active until a row of Queue is selected.
        for (title, count) in [("Private Track 8", 1), ("Private Track 7", 2), ("Private Track 3", 3)] {
            let row = list.buttons.matching(rowPredicate(title + ",")).firstMatch
            XCTAssertTrue(row.isHittable, "The screen does not show \(title).")
            row.tap()
            XCTAssertTrue(app.staticTexts["\(count) selected"].waitForExistence(timeout: 5))
            XCTAssertTrue(row.isSelected)
            XCTAssertEqual(remove.isEnabled, count == 3, "musicindex ADR 0171 R-QUEUESELECT-2 item 4")
            checkCurrent(app, "Private Track 6")
        }
        app.otherElements["queueCurrentRow"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["3 selected"].exists, "musicindex ADR 0171 R-QUEUESELECT-1 item 2")
        attach(app, "queue-select")
        try auditAccessibility(of: app, screen: "queue-select",
                               types: [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .trait])

        // The pill can end before slow checks do, so Undo comes first. The second Remove is for the other checks.
        remove.tap()
        let undo = app.buttons["Undo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "musicindex ADR 0171 R-QUEUESELECT-2 item 5: Remove shows no Undo.")
        undo.tap()
        checkUpNext(app, ["Private Track 2", "Private Track 3"])

        app.buttons["Select"].firstMatch.tap()
        for title in ["Private Track 8,", "Private Track 7,", "Private Track 3,"] {
            list.buttons.matching(rowPredicate(title)).firstMatch.tap()
        }
        remove.tap()
        XCTAssertTrue(app.buttons["Select"].firstMatch.waitForExistence(timeout: 5),
                      "musicindex ADR 0171 R-QUEUESELECT-2 item 9: Remove does not end Select mode.")
        checkUpNext(app, ["Private Track 2"])
        for title in ["Private Track 8,", "Private Track 7,"] {
            XCTAssertTrue(list.buttons.matching(rowPredicate(title)).firstMatch.exists,
                          "musicindex ADR 0171 R-QUEUESELECT-2 item 3: Remove removes \(title)")
        }
        attach(app, "queue-select-removed")

        // Add to Queue adds the copies in the sequence of the screen.
        app.buttons["Select"].firstMatch.tap()
        for title in ["Private Track 8,", "Private Track 7,"] { list.buttons.matching(rowPredicate(title)).firstMatch.tap() }
        actions.tap()
        let items = ["Play Next", "Add to Queue", "Add to Playlist…", "Add to Library", "Download"].map { app.buttons[$0].firstMatch }
        XCTAssertTrue(items[0].waitForExistence(timeout: 5))
        attach(app, "queue-select-actions")
        let positions = items.map(\.frame.midY)
        XCTAssertEqual(positions, positions.sorted(), "musicindex ADR 0171 R-QUEUESELECT-2 item 2")
        XCTAssertFalse(items[3].isEnabled, "musicindex ADR 0171 R-QUEUESELECT-2 item 8")
        items[1].tap()
        XCTAssertTrue(undo.waitForExistence(timeout: 5), "musicindex ADR 0174 R-NOTICE-6 item 1: two tracks show no Undo.")
        undo.tap()
        checkUpNext(app, ["Private Track 2"])

        app.buttons["Select"].firstMatch.tap()
        for title in ["Private Track 8,", "Private Track 7,"] { list.buttons.matching(rowPredicate(title)).firstMatch.tap() }
        actions.tap()
        XCTAssertTrue(items[1].waitForExistence(timeout: 5))
        items[1].tap()
        checkUpNext(app, ["Private Track 2", "Private Track 7", "Private Track 8"])

        // Cancel changes nothing.
        app.buttons["Select"].firstMatch.tap()
        list.buttons.matching(rowPredicate("Private Track 2,")).firstMatch.tap()
        app.buttons["Cancel"].firstMatch.tap()
        checkUpNext(app, ["Private Track 2", "Private Track 7", "Private Track 8"])
        checkCurrent(app, "Private Track 6")
    }

    /// musicindex ADR 0148 R-UICHECK-8: each tool goes through each of its reasons. The names are those of
    /// UITestQueueState, and the texts are those of musicindex ADR 0171 R-QUEUELOOK-3 item 11.
    func testTheGrayRandomAlbumShowsEachReason() throws {
        try checkReasons(tool: "addRandomAlbumButton", [
            ("The Library has had no Load event", "Your Library is still loading."),
            ("the Library is empty", "Your Library has no albums or EPs."),
            ("all albums are in the queue", "The queue already has tracks from every album and EP in your Library."),
        ])
    }

    func testTheGrayMoreFromShowsEachReason() throws {
        try checkReasons(tool: "queueMoreFromButton", [
            ("A music item is current before Load", "Your Library is still loading."),
            ("The queue is empty", "Play a track first."),
            ("The current item is a podcast episode", "This works only with music."),
            ("The queue has all releases of the artist",
             "The queue already has tracks from every release by this artist in your Library."),
            ("The complete album is in the context",
             "The queue already has this album, and your Library has no other release by this artist."),
            ("The album has only the current track", "There are no other tracks to add."),
        ])
    }

    func testTheGrayHistoryShowsItsReason() throws {
        try checkReasons(tool: "queueHistoryButton", [("Library and download eligibility", "Your history is empty.")])
    }

    private func checkReasons(tool identifier: String, _ states: [(name: String, text: String)]) throws {
        for (name, text) in states {
            guard let app = try launchApp(extraArguments: ["-RainbrookUITestQueueState", name]) else { return }
            app.buttons["Open the player"].firstMatch.tap()
            let queueButton = app.buttons["queueButton"].firstMatch
            XCTAssertTrue(queueButton.waitForExistence(timeout: 10), name)
            queueButton.tap()
            let tool = app.buttons[identifier].firstMatch
            XCTAssertTrue(tool.waitForExistence(timeout: 10), "\(name): the bar has no \(identifier).")
            XCTAssertTrue(tool.isEnabled, "musicindex ADR 0171 R-QUEUELOOK-3 item 4: \(identifier) does not accept a tap.")
            XCTAssertEqual(tool.value as? String, "Not available", "musicindex ADR 0148 R-UICHECK-8: \(name)")
            let before = rowTexts(app)
            XCTAssertFalse(before.isEmpty, name)
            // Only a row of Queue has a handle, so each other row with More is a row of Next from.
            let list = app.collectionViews["queueList"].firstMatch
            let hasContext = list.buttons.matching(identifier: "More").count > list.images.matching(identifier: "Reorder").count
            XCTAssertEqual(list.staticTexts["Next"].exists, hasContext,
                           "ADR 0034 §The tool bar of the queue screen item 4: \(name): the heading of Next from.")
            tool.tap()
            let reason = app.staticTexts[text].firstMatch
            XCTAssertTrue(reason.waitForExistence(timeout: 3), "musicindex ADR 0171 R-QUEUELOOK-3 item 11: \(name)")
            XCTAssertLessThanOrEqual(reason.frame.maxY, tool.frame.minY, "\(name): the reason is not above the bar.")
            attach(app, "queue-reason-\(name)")
            XCTAssertEqual(rowTexts(app), before, "\(name): the tap changes the queue.")
            XCTAssertTrue(reason.waitForNonExistence(timeout: 8), "musicindex ADR 0174 R-NOTICE-8 item 3: \(name)")
            app.terminate()
        }
    }

    private func rowTexts(_ app: XCUIApplication) -> [String] {
        let list = app.collectionViews["queueList"].firstMatch
        return (list.staticTexts.allElementsBoundByIndex + list.buttons.allElementsBoundByIndex).map(\.label)
    }

    /// The private tracks are in the Library, so another track row shows the state "In Library" and the time.
    private func checkRowParts(_ list: XCUIElement) {
        for part in ["minute", "second", "In Library", "Not in Library", "Downloaded"] {
            let found = list.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", part))
            XCTAssertEqual(found.count, 0, "musicindex ADR 0171 R-QUEUELOOK-1 item 2: a row shows \(part).")
        }
        let more = list.buttons.matching(identifier: "More").allElementsBoundByIndex.map(\.frame)
        for handle in list.images.matching(identifier: "Reorder").allElementsBoundByIndex.map(\.frame) {
            XCTAssertTrue(more.contains { abs($0.midY - handle.midY) < 12 && $0.midX < handle.midX },
                          "musicindex ADR 0171 R-QUEUELOOK-1 item 1: the handle is not at the right of More.")
        }
    }

    /// Plays track 1, puts tracks 2 and 3 in Queue, and opens the queue screen.
    private func openQueue(_ app: XCUIApplication) {
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        let release = button(app, "Private Test Release")
        XCTAssertTrue(release.waitForExistence(timeout: 10), "The test data has no private release.")
        release.tap()

        let first = button(app, "Private Track 1,")
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        first.tap()
        // Queue gets tracks 2 and 3 from the release page.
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
    }

    /// The list of the queue screen. The pages below the sheet also have track rows.
    private func queueList(_ app: XCUIApplication) -> XCUIElement {
        app.collectionViews.containing(.other, identifier: "queueCurrentRow").firstMatch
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

    /// Only a row of Queue has a drag handle.
    private func checkUpNext(_ app: XCUIApplication, _ titles: [String]) {
        let handles = app.images.matching(identifier: "Reorder").allElementsBoundByIndex.map(\.frame.midY).sorted()
        XCTAssertEqual(handles.count, titles.count, "musicindex ADR 0170 R-QUEUEROW-1 item 2: Queue is not \(titles).")
        for (middle, title) in zip(handles, titles) {
            let row = app.buttons.matching(rowPredicate(title + ",")).allElementsBoundByIndex
                .first { $0.frame.minY < middle && middle < $0.frame.maxY }
            XCTAssertNotNil(row, "musicindex ADR 0170 R-QUEUEROW-1 item 2: Queue has no \(title) in its place.")
        }
    }

    /// The slide to the right shows Play Next and Add to Queue, and More shows the menu of a list row.
    private func checkActions(_ app: XCUIApplication, row: XCUIElement, in list: XCUIElement, shot: String) {
        slideRight(row)
        XCTAssertTrue(app.buttons["Play Next"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Add to Queue"].firstMatch.isHittable)
        attach(app, "queue-slide-\(shot)")
        slideLeft(row)

        let middle = row.frame.midY
        let more = list.buttons.matching(identifier: "More").allElementsBoundByIndex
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
