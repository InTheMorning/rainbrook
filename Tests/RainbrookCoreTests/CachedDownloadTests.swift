import Foundation
import XCTest
@testable import RainbrookCore

final class CachedDownloadTests: XCTestCase {
    func testFullDownloadWithoutUsableParts() {
        XCTAssertEqual(CachedDownload.next(nil, rangeTasks: 0, mayWait: true), .full)
        XCTAssertEqual(CachedDownload.next(snapshot(64, []), rangeTasks: 0, mayWait: true), .full)
        XCTAssertEqual(CachedDownload.next(snapshot((256 << 20) + 1, [0..<8]), rangeTasks: 0, mayWait: true), .full)
        XCTAssertEqual(CachedDownload.next(snapshot(64, [0..<64]), rangeTasks: 1, mayWait: true,
                                           useFullDownload: true), .full)
    }

    func testCompleteFileCanBeStoredAfterTheLastRange() {
        let complete = snapshot(64, [0..<64])
        XCTAssertEqual(CachedDownload.next(complete, rangeTasks: 0, mayWait: true), .store(generation: 42))
        XCTAssertEqual(CachedDownload.next(complete, rangeTasks: 8, mayWait: false), .store(generation: 42))
    }

    func testWaitAndFirstMissingRange() {
        let partial = snapshot(64, [0..<8, 16..<32, 40..<64])
        XCTAssertEqual(CachedDownload.next(partial, rangeTasks: 0, mayWait: true), .wait)
        XCTAssertEqual(CachedDownload.next(partial, rangeTasks: 0, mayWait: false), .range(8..<16))
        XCTAssertEqual(CachedDownload.next(snapshot(64, [8..<16]), rangeTasks: 0, mayWait: false), .range(0..<8))
        XCTAssertEqual(CachedDownload.next(snapshot(64, [0..<16]), rangeTasks: 0, mayWait: false), .range(16..<64))
        XCTAssertEqual(CachedDownload.next(snapshot(256 << 20, [0..<8]), rangeTasks: 0, mayWait: false),
                       .range(8..<(256 << 20)))
    }

    func testRangeLimitAndProgress() {
        let partial = snapshot(64, [0..<16, 32..<48])
        XCTAssertEqual(CachedDownload.next(partial, rangeTasks: 7, mayWait: false), .range(16..<32))
        XCTAssertEqual(CachedDownload.next(partial, rangeTasks: 8, mayWait: false), .full)
        XCTAssertEqual(CachedDownload.progress(partial), 0.5)
        XCTAssertEqual(CachedDownload.progress(partial, received: 8..<24), 0.625)
    }

    func testTaskDescriptionRoundTripAndLegacyGUID() throws {
        let guid = "rb-download-v1//feed:track|part;next,more\n雪/last"
        let task = DownloadTaskDescription(trackGuid: guid, id: UUID(), rangeTasks: 8)
        XCTAssertEqual(DownloadTaskDescription(task.encoded, sessionID: 3), task)
        let legacy = try XCTUnwrap(DownloadTaskDescription(guid, sessionID: 3))
        XCTAssertEqual(legacy.trackGuid, guid)
        XCTAssertEqual(legacy.taskID, "3")
        XCTAssertEqual(legacy.rangeTasks, 0)
        XCTAssertNil(DownloadTaskDescription(nil, sessionID: 3))
    }

    private func snapshot(_ length: Int, _ loaded: [Range<Int>]) -> AudioCache.Snapshot {
        AudioCache.Snapshot(generation: 42, length: length, loaded: loaded,
                            isComplete: loaded == [0..<length])
    }
}
