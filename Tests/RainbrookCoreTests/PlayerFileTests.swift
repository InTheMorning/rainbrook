import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class PlayerFileTests: XCTestCase {
    private func bytes(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(
            forResource: name, withExtension: "json", subdirectory: "Vectors/player"
        ))
        return try Data(contentsOf: url)
    }

    private func item(_ number: Int) -> QueueItem {
        QueueItem(
            isExplicit: false, group: .music, id: String(format: "00000000-0000-0000-0000-%012d", number),
            feedGuid: "fixture-feed", trackGuid: "track-\(number)", title: "Track \(number)", artist: "Artist",
            imageUrl: "https://example.com/art.jpg", audioUrl: "https://example.com/\(number).mp3",
            candidates: TrackSources.candidates(audioURL: "https://example.com/\(number).mp3"), versions: [], durationSeconds: 123.25
        )
    }

    func testQueueFromSwiftEncoder() throws {
        let queue = PlaybackQueue.read(bytes: try bytes("iphone-queue"))
        XCTAssertEqual(queue.view(), MusicIndexFFI.QueueView(
            context: [item(3), item(4)], contextTitle: "Second context", contextPosition: 0,
            upNext: [item(6)], history: [item(3), item(2), item(1)], current: item(5),
            currentOrigin: .upNext, resumeSeconds: 12.3456789012345
        ))
    }

    func testQueueWithoutContextTitleFromSwiftEncoder() throws {
        let queue = PlaybackQueue.read(bytes: try bytes("iphone-queue-no-context-title"))
        XCTAssertEqual(queue.view(), MusicIndexFFI.QueueView(
            context: [], contextTitle: nil, contextPosition: nil, upNext: [], history: [],
            current: nil, currentOrigin: nil, resumeSeconds: 0
        ))
    }

    /// musicindex ADR 0170: the history can hold one item ID two times, and a tap sends the index in the full list.
    func testQueueRowsHaveOneIDEachAndKeepItWhenTheHistoryGrows() {
        let before = QueueRowEntry.entries([item(2), item(1)])
        let after = QueueRowEntry.entries([item(1), item(2), item(1)])
        XCTAssertEqual(after.map(\.index), [0, 1, 2])
        XCTAssertEqual(after.map(\.item), [item(1), item(2), item(1)])
        XCTAssertEqual(Set(after.map(\.id)).count, 3)
        XCTAssertEqual(after.dropFirst().map(\.id), before.map(\.id))
    }

    func testLogFromSwiftEncoder() throws {
        let log = try PlaybackLog.read(bytes: bytes("playback-log"))
        XCTAssertEqual(log.view(), [
            LogEntry(date: 800000000.25, text: "Play: Example station"),
            LogEntry(date: 800000061, text: "ICY: Artist - Title"),
            LogEntry(date: 800000120.5, text: "Stop")
        ])
        XCTAssertEqual(log.text(), """
        2026-05-09T06:13:20.250Z Play: Example station
        2026-05-09T06:14:21.000Z ICY: Artist - Title
        2026-05-09T06:15:20.500Z Stop
        """)
    }
}
