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
        XCTAssertEqual(TrackSources.start(trial)?.isFirst, true)
        let next = TrackSources.failed(.http(status: 404), in: trial)
        XCTAssertEqual(next?.url.absoluteString, second)
        XCTAssertEqual(next?.isFirst, false)
    }

    /// R-SOURCEORDER-3 item 4: the queue item of a Library track keeps each candidate of the track.
    func testTheQueueItemOfALibraryTrackKeepsItsCandidates() {
        let candidates = [
            MediaCandidate(kind: .enclosure, mimeType: "audio/mpeg", sources: [first]),
            MediaCandidate(kind: .alternate, mimeType: "audio/mpeg", sources: [second]),
        ]
        var track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "Track", artist: "Artist",
                                 releaseTitle: "Release", typeWord: "Track", audioURL: URL(string: first)!)
        track.candidates = candidates
        track.versions = [MediaCandidate(kind: .alternate, mimeType: "audio/mpeg",
                                         sources: ["https://media.example.org/instrumental.mp3"], rel: "instrumental")]
        XCTAssertEqual(track.queueItem.candidates, candidates)
        XCTAssertEqual(track.queueItem.versions, track.versions)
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

    /// R-SOURCEORDER-2 item 4: when the recovery after the first audio ends, the trial gives the next source. After
    /// the last source it gives no source.
    func testTheEndOfTheRecoveryGivesTheNextSource() {
        let trial = SourceTrial(candidates: [
            MediaCandidate(kind: .enclosure, mimeType: nil, sources: [first, second]),
        ])
        XCTAssertNotNil(TrackSources.start(trial))
        XCTAssertEqual(trial.step(input: .audioStarted), .keep)
        XCTAssertEqual(TrackSources.recoveryEnded(in: trial)?.url.absoluteString, second)
        XCTAssertEqual(trial.step(input: .audioStarted), .keep)
        XCTAssertNil(TrackSources.recoveryEnded(in: trial))
    }

    /// R-SOURCEORDER-2 item 4: before the first audio, the end of a recovery keeps the source.
    func testTheEndOfTheRecoveryBeforeTheFirstAudioGivesNoSource() {
        let trial = SourceTrial(candidates: [
            MediaCandidate(kind: .enclosure, mimeType: nil, sources: [first, second]),
        ])
        XCTAssertNotNil(TrackSources.start(trial))
        XCTAssertNil(TrackSources.recoveryEnded(in: trial))
    }

    /// R-SOURCEORDER-3 item 5: the app removes a type that AVPlayer does not play. A candidate with no type stays in
    /// its position.
    func testTheAppKeepsTheCandidatesThatItCanPlay() {
        let ogg = MediaCandidate(kind: .defaultAlternate, mimeType: "audio/ogg", sources: ["https://cdn.example.org/a.ogg"])
        let untyped = MediaCandidate(kind: .enclosure, mimeType: nil, sources: [first])
        let mp3 = MediaCandidate(kind: .alternate, mimeType: "audio/MPEG; charset=binary", sources: [second])
        let hls = MediaCandidate(kind: .alternate, mimeType: "application/vnd.apple.mpegurl", sources: [second])
        XCTAssertEqual(TrackSources.playable([ogg, untyped, mp3, hls]), [untyped, mp3, hls])
    }
}

extension MediaCandidate {
    init(kind: MediaCandidateKind, mimeType: String?, sources: [String], rel: String? = nil) {
        self.init(kind: kind, mimeType: mimeType, sources: sources, title: nil,
                  bitrate: nil, height: nil, lang: nil, codecs: nil, rel: rel)
    }
}
