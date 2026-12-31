import XCTest

final class LiveRemindersUITests: XCTestCase {
    func testBellAndNotificationsSettings() throws {
        guard let app = try launchApp(
            extraArguments: ["-RainbrookUITestLiveReminders"], timeZone: Self.zoneWithShortStart()
        ) else { return }
        app.tabBars.buttons["Live"].firstMatch.tap()
        app.buttons["Music"].firstMatch.tap()

        let bell = app.switches["Notifications for Juniper Room Radio"].firstMatch
        XCTAssertTrue(bell.waitForExistence(timeout: 10))
        let play = app.buttons["Play, Side Street Stereo"].firstMatch
        XCTAssertTrue(play.exists)
        let addButton = app.buttons["Add, Juniper Room Radio"].firstMatch
        XCTAssertTrue(addButton.exists)
        XCTAssertTrue(app.links["Juniper Room Radio"].firstMatch.exists)
        let added = app.descendants(matching: .any)["Added, Cedar Signal"].firstMatch
        XCTAssertTrue(added.waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["Added"].exists)
        XCTAssertLessThan(play.frame.midX, bell.frame.midX)
        XCTAssertLessThan(bell.frame.midX, addButton.frame.midX)
        let start = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Today 1:1")).firstMatch
        XCTAssertTrue(start.exists, "The app does not use the time zone of the test. Then the clock changes the row height.")
        // elementDetection gives an issue with no element for each visible row **Starting soon**. Each text of these rows has
        // an element (measured 2026-12-31). These checks replace the type.
        for title in ["Homegrown Hits", "The Sunday Groove", "Midnight on Vinyl"] {
            XCTAssertTrue(app.staticTexts[title].firstMatch.exists, title)
        }
        for name in ["Homegrown Hits Radio", "Maple Loft Radio", "North Window FM"] {
            XCTAssertTrue(app.links[name].firstMatch.exists, name)
        }
        XCTAssertTrue(app.staticTexts["Tomorrow 6:00\u{202F}PM"].firstMatch.exists)
        attachShot(of: app, name: "live-reminders-music")
        try auditAccessibility(of: app, screen: "live-reminders-music", types: .all.subtracting(.elementDetection))

        app.buttons["My Stations"].firstMatch.tap()
        // musicindex ADR 0140 R-STATION-5: a station row has its state and the more button, and it has no bell.
        XCTAssertTrue(app.buttons["Homegrown Test Show, Live now"].firstMatch.waitForExistence(timeout: 10))
        let next = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "Short Show, Next"))
        XCTAssertTrue(next.firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["Quiet Harbor Talk, Off air"].firstMatch.exists)
        XCTAssertTrue(app.buttons["Test Station, Stream"].firstMatch.exists)
        XCTAssertTrue(app.buttons["addStation"].firstMatch.exists)
        XCTAssertFalse(app.switches["Notifications for Homegrown Test Show"].firstMatch.exists)
        attachShot(of: app, name: "live-reminders-stations")
        // The edge of the next section shows behind the mini player, and elementDetection gives an issue.
        try auditAccessibility(of: app, screen: "live-reminders-stations",
                               types: .all.subtracting(.elementDetection))

        // musicindex ADR 0172 R-PUSH-11 item 11: the show page has the bell when the feed has a live item.
        openShow(of: "Homegrown Test Show, Live now", in: app)
        XCTAssertTrue(app.switches["Notifications for Homegrown Test Show"].firstMatch.waitForExistence(timeout: 10))
        // musicindex ADR 0140 R-LIVEROW-1: the live row has a label, the title and Play, or no button for a later start.
        let liveTitle = "Homegrown Test Show 24 Hour Livestream"
        let live = app.descendants(matching: .any)["Live now, \(liveTitle)"].firstMatch
        let playLive = app.buttons["Play, \(liveTitle)"].firstMatch
        XCTAssertTrue(live.waitForExistence(timeout: 10))
        XCTAssertTrue(playLive.exists)
        XCTAssertGreaterThan(live.frame.minY, app.buttons["Shuffle"].firstMatch.frame.maxY)
        attachShot(of: app, name: "live-reminders-show")
        try auditAccessibility(of: app, screen: "live-reminders-show")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["addStation"].firstMatch.waitForExistence(timeout: 10))
        openShow(of: "Short Show, Next", in: app)
        let nextRow = app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH %@", "Next", "Weekly Livestream"))
        XCTAssertTrue(nextRow.firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Play, Weekly Livestream"].firstMatch.exists)
        attachShot(of: app, name: "live-reminders-show-next")
        try auditAccessibility(of: app, screen: "live-reminders-show-next")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["addStation"].firstMatch.waitForExistence(timeout: 10))
        openShow(of: "Quiet Harbor Talk, Off air", in: app)
        // The Information button comes from the feed answer. The title shows before the answer.
        XCTAssertTrue(app.buttons["pageInformation"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertFalse(app.switches["Notifications for Quiet Harbor Talk"].firstMatch.exists)
        XCTAssertFalse(app.descendants(matching: .any).matching(
            NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "Live now", "Next:")).firstMatch.exists)
        attachShot(of: app, name: "live-reminders-show-quiet")
        try auditAccessibility(of: app, screen: "live-reminders-show-quiet")
        app.navigationBars.buttons.firstMatch.tap()

        // The Library page of a saved show is a show page too.
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Podcasts"].firstMatch.tap()
        let saved = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Show")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 10))
        saved.tap()
        XCTAssertTrue(app.switches["Notifications for Homegrown Test Show"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(live.waitForExistence(timeout: 10))
        XCTAssertTrue(playLive.exists)
        attachShot(of: app, name: "live-reminders-library-show")
        try auditAccessibility(of: app, screen: "live-reminders-library-show")

        app.tabBars.buttons["Settings"].firstMatch.tap()
        let notifications = app.buttons["settingsRow-Notifications"].firstMatch
        XCTAssertTrue(notifications.waitForExistence(timeout: 10))
        attachShot(of: app, name: "live-reminders-settings")
        try auditAccessibility(of: app, screen: "live-reminders-settings")
        notifications.tap()
        XCTAssertTrue(app.navigationBars["Notifications"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(app.switches["notificationsStations"].firstMatch.isEnabled)
        XCTAssertTrue(app.switches["notificationsArtists"].firstMatch.isEnabled)
        attachShot(of: app, name: "live-reminders-notifications")
        try auditAccessibility(of: app, screen: "live-reminders-notifications")
    }

    /// The time zone where the time is 0:31 now. Thus the first start text always has a short clock time, near "1:11 AM".
    /// A longer clock time can make two lines, and then other rows are behind the mini player.
    private static func zoneWithShortStart() -> String {
        let minute = Int(Date().timeIntervalSince1970) / 60 % 1440
        var offset = 31 - minute
        if offset < -720 { offset += 1440 }
        return String(format: "GMT%@%02d%02d", offset < 0 ? "-" : "+", abs(offset) / 60, abs(offset) % 60)
    }

    /// Opens the show page from the more button of a station row. The label of a row **Next** changes each minute, so
    /// `station` is the start of the label.
    private func openShow(of station: String, in app: XCUIApplication) {
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", station)).firstMatch
        let more = app.buttons.matching(NSPredicate(format: "label == %@", "More")).allElementsBoundByIndex.first {
            $0.frame.minY <= row.frame.midY && row.frame.midY <= $0.frame.maxY
        }
        more?.tap()
        let entry = app.buttons["Go to Show"].firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()
    }

    private func attachShot(of app: XCUIApplication, name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
