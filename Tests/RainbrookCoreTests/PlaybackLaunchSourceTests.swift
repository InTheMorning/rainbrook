import Foundation
import XCTest
@testable import RainbrookCore

final class PlaybackLaunchSourceTests: XCTestCase {
    private func shown(
        _ source: PlaybackLaunchSource?, stations: Set<String> = [], live: Set<String>? = [], queue: Bool = true
    ) -> PlaybackLaunchShown {
        PlaybackLaunchSource.shown(stored: source, stationIDs: stations, liveNowIDs: live, queueHasCurrent: queue)
    }

    func testStationKeptWithAndWithoutQueue() {
        for queue in [true, false] {
            XCTAssertEqual(shown(.station(id: "station"), stations: ["station"], queue: queue), .station(id: "station"))
        }
    }

    func testDeletedStationUsesQueue() {
        XCTAssertEqual(shown(.station(id: "deleted"), stations: ["other"]), .queueItem)
    }

    func testDeletedStationWithoutQueueShowsNothing() {
        XCTAssertEqual(shown(.station(id: "deleted"), queue: false), .nothing)
    }

    func testLiveItemLiveWithAndWithoutQueue() {
        for queue in [true, false] {
            XCTAssertEqual(shown(.liveItem(id: "live"), live: ["live"], queue: queue), .liveItem(id: "live"))
        }
    }

    func testLiveItemNotLiveUsesFallback() {
        XCTAssertEqual(shown(.liveItem(id: "ended"), live: ["other"]), .queueItem)
        XCTAssertEqual(shown(.liveItem(id: "ended"), live: ["other"], queue: false), .nothing)
    }

    func testUnknownLiveRowsUseFallback() {
        XCTAssertEqual(shown(.liveItem(id: "live"), live: nil), .queueItem)
        XCTAssertEqual(shown(.liveItem(id: "live"), live: nil, queue: false), .nothing)
    }

    func testQueueUsesCurrentItem() {
        XCTAssertEqual(shown(.queue), .queueItem)
        XCTAssertEqual(shown(.queue, queue: false), .nothing)
    }

    func testMissingSourceUsesFallback() {
        XCTAssertEqual(shown(nil), .queueItem)
        XCTAssertEqual(shown(nil, queue: false), .nothing)
    }

    func testFileStoreRoundTripOfEachSource() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("support/last-source.json")
        let store = PlaybackLaunchSourceFileStore(fileURL: url)
        for source in [PlaybackLaunchSource.queue, .station(id: "station"), .liveItem(id: "live")] {
            await store.save(source)
            let loaded = await PlaybackLaunchSourceFileStore(fileURL: url).load()
            XCTAssertEqual(loaded, source)
        }
    }

    func testMissingAndBadFilesUseFallback() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("last-source.json")
        let store = PlaybackLaunchSourceFileStore(fileURL: url)
        let missing = await store.load()
        XCTAssertNil(missing)
        XCTAssertEqual(shown(missing), .queueItem)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for bytes in [Data("not json".utf8), Data("{}".utf8)] {
            try bytes.write(to: url)
            let bad = await store.load()
            XCTAssertNil(bad)
            XCTAssertEqual(shown(bad), .queueItem)
            XCTAssertEqual(shown(bad, queue: false), .nothing)
        }
    }
}
