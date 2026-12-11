import Foundation
import MusicIndexFFI
import XCTest

/// Parity step 2: checks the session selection for the live item overlay.
final class LiveItemLinesRuleTests: XCTestCase {
    private let eventURL = "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w"
    /// A relay display state in the form of `JingleReplayTests`.
    private let relayBody = """
    {"track":{"album":"Kulture Collection","artist":"Matt Finlay",\
    "songLine":"Matt Finlay - Copenhagen Time","title":"Copenhagen Time",\
    "value":{"blockGuid":"song-block","eventGuid":"event-guid"}}}
    """

    private enum Step {
        case snapshot
        case icy(String)
        case alternateStream
    }

    /// The session rule: `DisplayView.relayTrack` in place of the timed track.
    private func sessionRule(_ steps: [Step]) throws -> Bool {
        let session = DisplaySession(event: try parseRelayEvent(uri: eventURL))
        var lastIcy: String?
        for step in steps {
            switch step {
            case .snapshot:
                _ = session.update(event: .relay(update: .snapshot(value: Data(relayBody.utf8)), bufferedAheadSeconds: 0))
                XCTAssertNotNil(session.view().lines, "The session must read the relay state.")
            case .icy(let text):
                lastIcy = text
                _ = session.update(event: .icyText(value: IcyText(text: text, titleAlone: nil, segmentFrame: nil)))
            case .alternateStream:
                lastIcy = nil
                _ = session.update(event: .alternateStream)
            }
        }
        let view = session.view()
        let icyTrack = view.hasIcy ? lastIcy.flatMap { icyTitleParse(text: $0) } : nil
        return view.valueEnded || (view.relayTrack == nil && icyTrack == nil)
    }

    private func check(_ steps: [Step], session: Bool, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(try sessionRule(steps), session, "session rule", file: file, line: line)
    }

    func testIcyTextThatMatchesTheRelayStateGivesTheSameResult() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time")], session: false)
    }

    func testIcyTextWithNoMatchGivesTheSameResult() throws {
        try check([.snapshot, .icy("Other Artist - Other Song")], session: false)
    }

    func testEmptyIcyTextWithNoRelayStateGivesTheSameResult() throws {
        try check([.icy("")], session: true)
    }

    func testAlternateStreamAfterIcyGivesTheSameResult() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time"), .alternateStream], session: true)
    }

    /// Orchestrator choice 2026-12-11: an empty ICY text after a snapshot shows the live item lines
    /// (ADR 0028 §The station identity).
    func testFirstIcyTextEmptyAfterASnapshotShowsTheLiveItemLines() throws {
        try check([.snapshot, .icy("")], session: true)
    }

    /// The same orchestrator choice, for an empty ICY text between songs.
    func testEmptyIcyTextBetweenSongsAfterASnapshotShowsTheLiveItemLines() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time"), .icy("")], session: true)
    }
}
