import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0150 R-SOURCEORDER-2: the player tries each source of a track in the order of the crate. The crate
/// cases in feed/cases/media-source-cases.json examine the order and the trial itself.
final class TrackSourcesTests: XCTestCase {
    private let first = "https://cdn.example.org/a.mp3"
    private let second = "https://mirror.example.org/a.mp3"

    func testTheAudioURLIsTheOneSourceWithTheNoAudioLimit() throws {
        let candidates = TrackSources.candidates(audioURL: first)
        XCTAssertEqual(candidates, [MediaCandidate(kind: .enclosure, mimeType: nil, sources: [first])])
        let start = try XCTUnwrap(TrackSources.start(SourceTrial(candidates: candidates)))
        XCTAssertEqual(start.url.absoluteString, first)
        XCTAssertEqual(start.noAudioSeconds, Int(noAudioSeconds()))
        XCTAssertEqual(start.noAudioSeconds, 15)
    }

    /// The check of ADR 0150 for Rainbrook: a first source that gives 404 plays the second source.
    func testAFirstSourceWith404PlaysTheSecondSource() throws {
        let trial = SourceTrial(candidates: [
            MediaCandidate(kind: .enclosure, mimeType: "audio/mpeg", sources: [first]),
            MediaCandidate(kind: .alternate, mimeType: "audio/mpeg", sources: [second]),
        ])
        XCTAssertEqual(TrackSources.start(trial)?.url.absoluteString, first)
        XCTAssertEqual(TrackSources.failed(.http(status: 404), in: trial)?.url.absoluteString, second)
    }

    /// R-SOURCEORDER-2 item 3: the load error comes only after the last source fails.
    func testTheLastFailureGivesNoSource() {
        let trial = SourceTrial(candidates: TrackSources.candidates(audioURL: first))
        XCTAssertNotNil(TrackSources.start(trial))
        XCTAssertNil(TrackSources.failed(.noAudio, in: trial))
    }

    /// R-SOURCEORDER-2 item 4: after the first audio the trial keeps the source.
    func testAFailureAfterTheFirstAudioKeepsTheSource() {
        let trial = SourceTrial(candidates: [
            MediaCandidate(kind: .enclosure, mimeType: nil, sources: [first, second]),
        ])
        XCTAssertNotNil(TrackSources.start(trial))
        XCTAssertEqual(trial.step(input: .audioStarted), .keep)
        XCTAssertNil(TrackSources.failed(.transport, in: trial))
    }
}
