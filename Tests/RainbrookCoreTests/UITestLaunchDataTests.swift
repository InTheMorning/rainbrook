import Foundation
import XCTest
@testable import RainbrookCore

/// UI check task 003: the fixed data of the UI tests.
final class UITestLaunchDataTests: XCTestCase {
    func testArgumentIsRequiredForTheTestData() {
        XCTAssertTrue(UITestLaunchData.isRequested(["app", "-RainbrookUITestData"]))
        XCTAssertFalse(UITestLaunchData.isRequested(["app"]))
    }

    func testStateIdentifierNamesEachValueThatChangesTheAudit() {
        XCTAssertEqual(
            UITestLaunchData.expectedStateIdentifier,
            "rainbrook-ui-test-state size=UICTContentSizeCategoryL appearance=light reduceTransparency=off"
        )
        XCTAssertNotEqual(
            UITestLaunchData.stateIdentifier(contentSize: "UICTContentSizeCategoryL", dark: false, reduceTransparency: true),
            UITestLaunchData.expectedStateIdentifier
        )
        XCTAssertNotEqual(
            UITestLaunchData.stateIdentifier(contentSize: "UICTContentSizeCategoryL", dark: true, reduceTransparency: false),
            UITestLaunchData.expectedStateIdentifier
        )
    }

    func testResetRemovesStoredDataAndStoresOneTestStation() throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Rainbrook"), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: folder.appendingPathComponent("Rainbrook/library.json"))
        let store = StationStore(defaults: defaults)
        let saved = store.read(baseURL: MusicIndexClient.defaultBase)
        _ = saved.update(event: .addTyped(id: "live", name: "Saved Live Station", stream: "https://radio.example.org/live",
                                          alternateStream: "", trackInfo: ""))
        store.save(saved)
        defaults.set(true, forKey: "rainbrook.someSetting")

        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [folder])

        XCTAssertNil(defaults.object(forKey: "rainbrook.someSetting"))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
        let view = store.read(baseURL: MusicIndexClient.defaultBase).view()
        XCTAssertEqual(view.rows.map(\.name), ["Test Station"])
        XCTAssertEqual(view.selected, UITestLaunchData.stationID)
        XCTAssertTrue(UITestLaunchData.stationStream.contains(".invalid/"), "The test station must not be a live station.")
    }
}
