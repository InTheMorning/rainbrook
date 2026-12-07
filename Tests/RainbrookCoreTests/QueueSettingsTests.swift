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

    func testDefaultIsStopAndIsStored() {
        XCTAssertEqual(QueueSettings(defaults: defaults).endAction, .stop)
        XCTAssertEqual(defaults.string(forKey: QueueSettings.endActionKey), QueueEndAction.stop.rawValue)
    }

    func testEachActionPersists() {
        for action in QueueEndAction.allCases {
            QueueSettings(defaults: defaults).endAction = action
            XCTAssertEqual(QueueSettings(defaults: defaults).endAction, action)
            XCTAssertEqual(defaults.string(forKey: QueueSettings.endActionKey), action.rawValue)
        }
    }

    func testEarlierSwitchMovesOnlyOnce() {
        for enabled in [true, false] {
            defaults.removeObject(forKey: QueueSettings.endActionKey)
            defaults.set(enabled, forKey: QueueSettings.thenPlayStationKey)
            let expected: QueueEndAction = enabled ? .playStation : .stop
            XCTAssertEqual(QueueSettings(defaults: defaults).endAction, expected)
            XCTAssertNil(defaults.object(forKey: QueueSettings.thenPlayStationKey))
            XCTAssertEqual(defaults.string(forKey: QueueSettings.endActionKey), expected.rawValue)
            defaults.set(!enabled, forKey: QueueSettings.thenPlayStationKey)
            XCTAssertEqual(QueueSettings(defaults: defaults).endAction, expected)
        }
    }

    func testUnknownActionGivesStopWithoutReadingEarlierSwitch() {
        defaults.set("unknown", forKey: QueueSettings.endActionKey)
        defaults.set(true, forKey: QueueSettings.thenPlayStationKey)
        XCTAssertEqual(QueueSettings(defaults: defaults).endAction, .stop)
    }
}
