import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The case file `api/cases/player/launch-source-cases.json` of musicindex-lib proves the launch rule.
/// This test proves that the app reads and writes `last-source.json` through the crate.
final class PlaybackLaunchSourceFileStoreTests: XCTestCase {
    func testStoreReadsTheSwiftFormAndWritesThroughTheCrate() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("support/last-source.json")
        let store = PlaybackLaunchSourceFileStore(fileURL: url)

        let missing = await store.load()
        XCTAssertEqual(missing, .queue)

        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"station":{"id":"station-a"}}"#.utf8).write(to: url)
        let swiftForm = await store.load()
        XCTAssertEqual(swiftForm, .station(id: "station-a"))

        await store.save(.liveItem(id: "live-a"))
        XCTAssertEqual(try Data(contentsOf: url), lastSourceJson(source: .liveItem(id: "live-a")))
        let saved = await store.load()
        XCTAssertEqual(saved, .liveItem(id: "live-a"))
        XCTAssertEqual(launchShown(stored: saved, stationIds: [], liveNowIds: nil, queueHasCurrent: true), .waitForLive)
    }
}
