import XCTest

final class LiveRemindersUITests: XCTestCase {
    func testBellAndNotificationsSettings() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestLiveReminders"]) else { return }
        app.tabBars.buttons["Live"].firstMatch.tap()
        app.buttons["Music"].firstMatch.tap()

        let bell = app.switches["Notifications for Juniper Room Radio"].firstMatch
        XCTAssertTrue(bell.waitForExistence(timeout: 10))
        let play = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Side Street Stereo")).firstMatch
        XCTAssertTrue(play.exists)
        let add = app.buttons.matching(NSPredicate(format: "label == %@", "Add")).allElementsBoundByIndex.first {
            $0.frame.minY <= bell.frame.midY && bell.frame.midY <= $0.frame.maxY
        }
        let addButton = try XCTUnwrap(add)
        XCTAssertLessThan(play.frame.midX, bell.frame.midX)
        XCTAssertLessThan(bell.frame.midX, addButton.frame.midX)
        attachShot(of: app, name: "live-reminders-music")
        try auditAccessibility(of: app, screen: "live-reminders-music")

        app.buttons["My Stations"].firstMatch.tap()
        let feed = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "From a feed")).firstMatch
        XCTAssertTrue(feed.waitForExistence(timeout: 10))
        XCTAssertTrue(app.switches["Notifications for Cedar Signal"].firstMatch.exists)
        attachShot(of: app, name: "live-reminders-stations")
        try auditAccessibility(of: app, screen: "live-reminders-stations")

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

    private func attachShot(of app: XCUIApplication, name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
