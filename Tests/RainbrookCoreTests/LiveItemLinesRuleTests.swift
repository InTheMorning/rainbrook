import Foundation
import MusicIndexFFI
import RainbrookCore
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
        case relay(String)
        case icy(String)
        case alternateStream
    }

    private let names = StationLines(
        liveItem: LiveTabRow(
            isExplicit: false, group: .music, status: "live", added: false, id: "item", section: .liveNow, feedGuid: "feed",
            title: "Live Show", feedTitle: "Show Feed", imageUrl: nil, scheduledStart: nil, scheduledEnd: nil,
            streamUrl: nil, candidates: [], versions: [], liveValues: [], showsLiveDot: true, canPlay: true
        ),
        stationName: "Radio Test"
    )
    private let liveLines = TrackLines(title: "Live Show", artist: "Show Feed", artwork: nil, album: nil, date: nil)

    private func lines(_ steps: [Step]) throws -> TrackLines {
        let session = DisplaySession(event: try parseRelayEvent(uri: eventURL))
        for step in steps {
            switch step {
            case .snapshot:
                _ = session.update(event: .relay(update: .snapshot(value: Data(relayBody.utf8)), bufferedAheadSeconds: 0))
                XCTAssertNotNil(
                    session.view(fallbackTitle: names.fallbackTitle).lines, "The session must read the relay state."
                )
            case .relay(let body):
                _ = session.update(event: .relay(update: .snapshot(value: Data(body.utf8)), bufferedAheadSeconds: 0))
            case .icy(let text):
                _ = session.update(event: .icyText(value: IcyText(text: text, titleAlone: nil, segmentFrame: nil)))
            case .alternateStream:
                _ = session.update(event: .alternateStream)
            }
        }
        let view = session.view(fallbackTitle: names.fallbackTitle)
        return names.select(track: view.lines, identity: nil, valueEnded: view.valueEnded)
    }

    private func check(_ steps: [Step], showsLiveItem: Bool, file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(try lines(steps) == liveLines, showsLiveItem, file: file, line: line)
    }

    func testIcyTextThatMatchesTheRelayStateGivesTheSameResult() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time")], showsLiveItem: false)
    }

    func testIcyTextWithNoMatchGivesTheSameResult() throws {
        try check([.snapshot, .icy("Other Artist - Other Song")], showsLiveItem: false)
    }

    func testEmptyIcyTextWithNoRelayStateGivesTheSameResult() throws {
        try check([.icy("")], showsLiveItem: true)
    }

    func testAlternateStreamAfterIcyGivesTheSameResult() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time"), .alternateStream], showsLiveItem: true)
    }

    /// Orchestrator choice 2026-12-11: an empty ICY text after a snapshot shows the live item lines
    /// (ADR 0028 §The station identity).
    func testFirstIcyTextEmptyAfterASnapshotShowsTheLiveItemLines() throws {
        try check([.snapshot, .icy("")], showsLiveItem: true)
    }

    /// The same orchestrator choice, for an empty ICY text between songs.
    func testEmptyIcyTextBetweenSongsAfterASnapshotShowsTheLiveItemLines() throws {
        try check([.snapshot, .icy("Matt Finlay - Copenhagen Time"), .icy("")], showsLiveItem: true)
    }

    /// Orchestrator choice 2026-12-23: the lines decide, because a relay track with no data is not nil.
    func testARelayTrackWithNoDataShowsTheLiveItemLines() throws {
        try check([.relay(#"{"track":{"artist":"","title":""}}"#)], showsLiveItem: true)
    }

    /// Orchestrator choice 2026-12-23: the fallback title of a live item is its title, not the station name.
    func testARelayTrackWithOnlyAnArtistShowsTheLiveItemTitle() throws {
        let lines = try lines([.relay(#"{"track":{"artist":"Matt Finlay","title":""}}"#)])
        XCTAssertEqual(lines.title, "Live Show")
        XCTAssertEqual(lines.artist, "Matt Finlay")
    }

    func testAnEndedValueShowsTheLiveItemLines() {
        let track = TrackLines(title: "Song", artist: "Artist", artwork: nil, album: nil, date: nil)
        XCTAssertEqual(names.select(track: track, identity: nil, valueEnded: true), liveLines)
    }
}
