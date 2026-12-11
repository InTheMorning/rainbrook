import Foundation
import MusicIndexFFI
import XCTest

/// Parity step 2: compares the two rules that select the live item lines.
///
/// - The Swift rule is in `TrackInfoModel.updateLines`: `relayTrack == nil && sync.icyTrack() == nil`.
///   `relayTrack` is the timed track. After the first ICY text, no timed apply sets it.
/// - The session rule uses `DisplayView.relayTrack` in place of the timed track. With ICY, that is the
///   relay state that the ICY text selects. The view has no ICY track, so the rule parses the last ICY text.
///
/// Each case records the result of the two rules. The test does not select the correct rule.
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

    /// The Swift rule, with the same steps as `TrackInfoModel.handle(_:)` and `icyTextChanged(_:)`.
    private func swiftRule(_ steps: [Step]) throws -> Bool {
        let sync = IcySync()
        var timed: RelayTrackDisplay?
        for step in steps {
            switch step {
            case .snapshot:
                let track = try decodeTrackDisplay(body: Data(relayBody.utf8))
                _ = sync.receive(track: track, holdValueEnd: false)
                if !sync.hasIcy() {
                    timed = track
                }
            case .icy(let text):
                sync.receiveIcyText(icy: IcyText(text: text, titleAlone: nil, segmentFrame: nil))
            case .alternateStream:
                sync.resetIcy()
                timed = nil
            }
        }
        return timed == nil && sync.icyTrack() == nil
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
        return view.relayTrack == nil && icyTrack == nil
    }

    private func check(_ steps: [Step], swift: Bool?, session: Bool, file: StaticString = #filePath, line: UInt = #line) throws {
        if let swift {
            XCTAssertEqual(try swiftRule(steps), swift, "Swift rule", file: file, line: line)
        }
        XCTAssertEqual(try sessionRule(steps), session, "session rule", file: file, line: line)
    }

    func testIcyTextThatMatchesTheRelayStateGivesTheSameResult() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time")], swift: false, session: false)
    }

    func testIcyTextWithNoMatchGivesTheSameResult() throws {
        try check([.snapshot, .icy("Other Artist - Other Song")], swift: false, session: false)
    }

    func testEmptyIcyTextWithNoRelayStateGivesTheSameResult() throws {
        try check([.icy("")], swift: true, session: true)
    }

    func testAlternateStreamAfterIcyGivesTheSameResult() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time"), .alternateStream], swift: true, session: true)
    }

    /// Orchestrator choice 2026-12-11: an empty ICY text after a snapshot shows the live item lines
    /// (ADR 0028 §The station identity). The Swift rule showed the default title, which is a defect.
    func testFirstIcyTextEmptyAfterASnapshotShowsTheLiveItemLines() throws {
        try check([.snapshot, .icy("")], swift: nil, session: true)
    }

    /// The same orchestrator choice, for an empty ICY text between songs.
    func testEmptyIcyTextBetweenSongsAfterASnapshotShowsTheLiveItemLines() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time"), .icy("")], swift: nil, session: true)
    }
}
