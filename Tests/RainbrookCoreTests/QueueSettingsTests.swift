import Foundation
import XCTest
@testable import RainbrookCore

final class QueueSettingsTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        suiteName = "QueueSettingsTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testStationDoesNotPlayByDefault() {
        XCTAssertFalse(QueueSettings(defaults: defaults).thenPlayStation)
    }

    func testStationChoicePersists() {
        QueueSettings(defaults: defaults).thenPlayStation = true
        XCTAssertTrue(QueueSettings(defaults: defaults).thenPlayStation)
        XCTAssertTrue(defaults.bool(forKey: QueueSettings.thenPlayStationKey))
        QueueSettings(defaults: defaults).thenPlayStation = false
        XCTAssertFalse(QueueSettings(defaults: defaults).thenPlayStation)
    }
}
