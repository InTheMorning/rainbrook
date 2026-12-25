import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class PlayerSourcesTests: XCTestCase {
    private let main = MediaCandidate(kind: .enclosure, mimeType: "audio/mpeg", sources: ["https://media.example.org/main.mp3"])
    private let format = MediaCandidate(kind: .alternate, mimeType: "video/mp4", sources: ["https://media.example.org/video file.mp4"])
    private let version = MediaCandidate(kind: .alternate, mimeType: "audio/mpeg", sources: ["https://media.example.org/version.mp3"])
    private let otherVersion = MediaCandidate(kind: .alternate, mimeType: "audio/mpeg", sources: ["https://media.example.org/other.mp3"])

    func testMediaOfAnEarlierPlayDoesNotChangeTheList() {
        var sources = PlayerSources()
        sources.begin(item: .track, candidates: [main], versions: [])
        let trial = sources.usualTrial()
        sources.started(TrackSources.start(trial))
        let media = TrackMedia(candidates: [main, format], versions: [version])

        XCTAssertFalse(sources.receive(media, playID: "old", currentPlayID: "current"))
        XCTAssertEqual(sources.selection(playID: "current", language: "en")?.showsControl, false)
        XCTAssertTrue(sources.receive(media, playID: "current", currentPlayID: "current"))
        let selection = sources.selection(playID: "current", language: "en")
        XCTAssertEqual(selection?.entries.map(\.candidate), [main, format, version])
        XCTAssertEqual(selection?.entries.first(where: \.isCurrent)?.candidate, main)
        XCTAssertNil(TrackSources.failed(.noAudio, in: trial))
    }

    func testTheListMarksTheURLOfTheTrialAfterFailure() throws {
        var sources = makeSources()
        let trial = sources.usualTrial()
        let first = try XCTUnwrap(TrackSources.start(trial))
        sources.started(first)
        XCTAssertEqual(sources.currentURL, main.sources.first)
        XCTAssertEqual(sources.selection(playID: nil, language: "en")?.entries.first(where: \.isCurrent)?.candidate, main)

        let next = try XCTUnwrap(TrackSources.failed(.noAudio, in: trial))
        XCTAssertNotEqual(next.url.absoluteString, next.urlText)
        sources.started(next)
        XCTAssertEqual(sources.currentURL, format.sources.first)
        XCTAssertEqual(sources.selection(playID: nil, language: "en")?.entries.first(where: \.isCurrent)?.candidate, format)
        sources.end()
        XCTAssertNil(sources.currentURL)
        XCTAssertNil(sources.selection(playID: nil, language: "en"))
    }

    func testSelectionStartsAFormatAtThePlayPositionAndAVersionAtZero() throws {
        var sources = makeSources()
        let video = try entry(format, in: sources)
        XCTAssertEqual(sources.select(video, playID: nil, position: 23)?.start, 23)
        let alternate = try entry(version, in: sources)
        XCTAssertEqual(sources.select(alternate, playID: nil, position: 23)?.start, 0)
        let other = try entry(otherVersion, in: sources)
        XCTAssertEqual(sources.select(other, playID: nil, position: 7)?.start, 0)
        XCTAssertEqual(sources.select(video, playID: nil, position: 9)?.start, 23)
        XCTAssertEqual(sources.select(video, playID: nil, position: 30)?.start, 30)

        var live = makeSources(item: .liveItem)
        let liveVersion = try entry(version, in: live)
        let selection = try XCTUnwrap(live.select(liveVersion, playID: nil, position: 23))
        XCTAssertNil(selection.start)
        XCTAssertEqual(selection.first.urlText, version.sources.first)
    }

    func testFailedVersionReturnsToTheStoredPositionOfTheMainRecording() throws {
        var sources = makeSources()
        let alternate = try entry(version, in: sources)
        let selection = try XCTUnwrap(sources.select(alternate, playID: nil, position: 23))
        let selected = selection.first
        XCTAssertEqual(selected.urlText, version.sources.first)
        sources.started(selected)
        _ = selection.trial.step(input: .audioStarted)
        sources.keepVersionPosition(7)
        XCTAssertEqual(sources.resumePosition(storedPosition: 23), 7)
        let next = try XCTUnwrap(TrackSources.recoveryEnded(in: selection.trial))
        XCTAssertEqual(next.urlText, main.sources.first)
        sources.started(next)
        XCTAssertEqual(sources.resumePosition(storedPosition: 23), 23)
        XCTAssertEqual(TrackSources.failed(.noAudio, in: selection.trial)?.urlText, format.sources.first)
        XCTAssertNil(TrackSources.failed(.noAudio, in: selection.trial))
    }

    func testASelectionContinuesAfterItsItemIsLostAndEndsAfterAFailure() throws {
        var sources = makeSources()
        XCTAssertNil(sources.selectedTrial(playID: nil))
        let selection = try XCTUnwrap(sources.select(entry(version, in: sources), playID: nil, position: 23))
        sources.started(selection.first)
        sources.keepVersionPosition(7)
        let again = try XCTUnwrap(sources.selectedTrial(playID: nil))
        XCTAssertEqual(again.first.urlText, version.sources.first)
        sources.started(again.first)
        XCTAssertEqual(sources.resumePosition(storedPosition: 23), 7)
        sources.started(try XCTUnwrap(TrackSources.failed(.noAudio, in: again.trial)))
        XCTAssertFalse(sources.hasSelection)
    }

    /// musicindex ADR 0165 R-SELECT-3 item 1: the other candidates include the formats of the track read.
    func testTheTrialOfASelectionHasTheFormatsOfTheTrackRead() throws {
        var sources = PlayerSources()
        sources.begin(item: .track, candidates: [main], versions: [])
        sources.receive(TrackMedia(candidates: [main, format], versions: [version]), playID: "play", currentPlayID: "play")
        let entry = try XCTUnwrap(sources.selection(playID: "play", language: "en")?.entries.last)
        let trial = try XCTUnwrap(sources.select(entry, playID: "play", position: 0)).trial
        XCTAssertEqual(TrackSources.failed(.noAudio, in: trial)?.urlText, main.sources.first)
        XCTAssertEqual(TrackSources.failed(.noAudio, in: trial)?.urlText, format.sources.first)
    }

    func testNextPlayStartsWithTheUsualOrder() throws {
        var sources = makeSources()
        let video = try entry(format, in: sources)
        let selection = try XCTUnwrap(sources.select(video, playID: nil, position: 23))
        sources.started(selection.first)
        XCTAssertEqual(sources.currentURL, format.sources.first)
        let currentVideo = try entry(format, in: sources)
        XCTAssertNil(sources.select(currentVideo, playID: nil, position: 23))
        sources.begin(item: .track, candidates: [main, format], versions: [version])
        XCTAssertEqual(TrackSources.start(sources.usualTrial())?.urlText, main.sources.first)
    }

    func testTypedStationMenuKeepsTheOrderOfTheEditorFields() throws {
        var sources = PlayerSources()
        for candidates in [[main, format], [format, main]] {
            sources.begin(item: .typedStation, candidates: candidates, versions: [])
            sources.started(TrackSources.start(sources.usualTrial()))
            let menu = try XCTUnwrap(sources.selection(playID: nil, language: "en"))
            XCTAssertTrue(menu.showsControl)
            XCTAssertEqual(menu.entries.map(\.label), ["Stream", "Alternate stream"])
            XCTAssertEqual(menu.entries.map(\.candidate), [main, format])
            XCTAssertEqual(menu.entries.first(where: \.isCurrent)?.candidate, candidates.first)
        }
    }

    func testTypedStationAndTrackWithOneEntryHaveNoLine() {
        var sources = PlayerSources()
        sources.begin(item: .typedStation, candidates: [main], versions: [])
        XCTAssertEqual(sources.selection(playID: nil, language: "en")?.showsControl, false)
        sources.begin(item: .track, candidates: [main], versions: [])
        XCTAssertEqual(sources.selection(playID: nil, language: "en")?.showsControl, false)
    }

    func testSelectingTheAlternateStreamChangesTheTrialAndGivesAStationEvent() throws {
        var sources = PlayerSources()
        sources.begin(item: .typedStation, candidates: [main, format], versions: [])
        sources.started(TrackSources.start(sources.usualTrial()))
        let current = try entry(main, in: sources)
        XCTAssertNil(sources.select(current, playID: nil, position: 0, stationID: "station"))

        let alternate = try entry(format, in: sources)
        let selection = try XCTUnwrap(sources.select(alternate, playID: nil, position: 0, stationID: "station"))
        guard case .selectStream(let id, let candidate)? = selection.stationEvent else {
            return XCTFail("Expected a stream selection event.")
        }
        XCTAssertEqual(id, "station")
        XCTAssertEqual(candidate, format)
        XCTAssertNil(selection.start)
        XCTAssertEqual(selection.first.urlText, format.sources.first)
        sources.started(selection.first)
        XCTAssertTrue(try entry(format, in: sources).isCurrent)

        let next = try XCTUnwrap(TrackSources.failed(.noAudio, in: selection.trial))
        XCTAssertEqual(next.urlText, main.sources.first)
        sources.started(next)
        let fallback = try entry(main, in: sources)
        XCTAssertTrue(fallback.isCurrent)
        XCTAssertFalse(try entry(format, in: sources).isCurrent)
        XCTAssertNil(sources.select(fallback, playID: nil, position: 0, stationID: "station"))
        XCTAssertNil(TrackSources.failed(.noAudio, in: selection.trial))
    }

    func testSelectingTrackOrLiveSourcesGivesNoStationEvent() throws {
        var track = makeSources()
        let trackFormat = try entry(format, in: track)
        let trackSelection = try XCTUnwrap(track.select(trackFormat, playID: nil, position: 0))
        XCTAssertNil(trackSelection.stationEvent)

        for stationID in [nil, "feed-station"] {
            var live = makeSources(item: .liveItem)
            let liveFormat = try entry(format, in: live)
            let liveSelection = try XCTUnwrap(live.select(liveFormat, playID: nil, position: 0, stationID: stationID))
            XCTAssertNil(liveSelection.stationEvent)
        }
    }

    // musicindex ADR 0165 R-SELECT-7: the group Quality.

    private let high = HlsVariant(bandwidth: 140_800, url: "https://media.example.org/high.m3u8", averageBandwidth: nil,
                                  height: nil, codecs: "mp4a.40.2", separateAudio: false)
    private let low = HlsVariant(bandwidth: 52_800, url: "https://media.example.org/low.m3u8", averageBandwidth: nil,
                                 height: nil, codecs: "mp4a.40.2", separateAudio: false)

    func testAStationWithOneSourceShowsTheLineAndTheGroupQuality() throws {
        let (sources, _) = try station(.typedStation, candidates: [main])
        let menu = try XCTUnwrap(sources.selection(playID: nil, language: "en"))
        XCTAssertTrue(menu.showsControl)
        XCTAssertEqual(menu.currentLabel, "Stream")
        XCTAssertEqual(menu.qualityTitle, "Quality")
        XCTAssertEqual(menu.qualityEntries.map(\.label), ["Usual quality", "141 kbps", "53 kbps"])
        XCTAssertEqual(menu.qualityEntries.map(\.isCurrent), [true, false, false])
        XCTAssertEqual(menu.qualityEntries.map(\.variant), [nil, high, low])
    }

    func testATrackAndASourceWithNoVariantHaveNoGroupQuality() throws {
        var track = makeSources()
        XCTAssertNil(track.playback(masterURL: main.sources[0], variants: [high, low]))
        XCTAssertEqual(track.selection(playID: nil, language: "en")?.qualityEntries, [])

        var (sources, _) = try station(.typedStation)
        XCTAssertNil(sources.playback(masterURL: main.sources[0], variants: []))
        XCTAssertEqual(sources.selection(playID: nil, language: "en")?.qualityEntries, [])
    }

    func testASelectedQualityStartsTheSameSourceAndOnlyATypedStationStoresIt() throws {
        for item in [SelectionItem.typedStation, .feedStation, .liveItem] {
            var (sources, trial) = try station(item)
            _ = trial.step(input: .audioStarted)

            let selection = try XCTUnwrap(sources.selectQuality(quality(high, in: sources), in: trial, stationID: "station"))
            XCTAssertEqual(selection.source?.urlText, main.sources.first)
            XCTAssertEqual(sources.playback(masterURL: main.sources[0], variants: [high, low])?.variant, high)
            XCTAssertTrue(try quality(high, in: sources).isCurrent)

            XCTAssertNil(sources.selectQuality(try quality(high, in: sources), in: trial, stationID: "station"))

            let back = try XCTUnwrap(sources.selectQuality(quality(nil, in: sources), in: trial, stationID: "station"))
            XCTAssertEqual(sources.playback(masterURL: main.sources[0], variants: [high, low])?.variant, low)

            guard item == .typedStation else {
                XCTAssertNil(selection.stationEvent)
                XCTAssertNil(back.stationEvent)
                continue
            }
            guard case .selectQuality("station", 140_800)? = selection.stationEvent,
                  case .selectQuality("station", nil)? = back.stationEvent else {
                return XCTFail("Expected the two quality events.")
            }
        }
    }

    func testAStoredBandwidthIsTheMaximumOfTheNextPlay() throws {
        let (sources, _) = try station(.typedStation, stored: 140_800)
        XCTAssertTrue(try quality(high, in: sources).isCurrent)
    }

    /// Item 8: the usual quality of the same source, then the next source, before and after the first audio.
    func testAfterAFailedQualityTheUsualQualityIsNextAndThenTheNextSource() throws {
        for played in [false, true] {
            var (sources, trial) = try station(.typedStation, stored: 140_800)
            func fail() -> TrialSource? {
                guard played else { return sources.failed(.noAudio, in: trial) }
                _ = trial.step(input: .audioStarted)
                return sources.recoveryEnded(in: trial)
            }
            XCTAssertEqual(fail()?.urlText, main.sources.first)
            XCTAssertEqual(sources.playback(masterURL: main.sources[0], variants: [high, low])?.variant, low)
            XCTAssertTrue(try quality(nil, in: sources).isCurrent)
            XCTAssertEqual(fail()?.urlText, format.sources.first)
        }
    }

    /// musicindex ADR 0140 R-STATION-3 item 5: the entry is current after the failure, and the station has the value.
    func testUsualQualityRemovesTheStoredBandwidthAfterTheVariantFailed() throws {
        for item in [SelectionItem.typedStation, .feedStation] {
            let (sources, trial) = try station(item, stored: item == .typedStation ? 140_800 : nil)
            _ = trial.step(input: .audioStarted)
            if item == .typedStation { XCTAssertNotNil(sources.failed(.transport, in: trial)) }
            let selection = sources.selectQuality(try quality(nil, in: sources), in: trial, stationID: "station")
            guard item == .typedStation else {
                XCTAssertNil(selection)
                continue
            }
            XCTAssertNil(try XCTUnwrap(selection).source)
            guard case .selectQuality("station", nil)? = selection?.stationEvent else {
                return XCTFail("Expected the event that removes the value.")
            }
        }
    }

    func testADifferentFormatEndsTheQualityOfALiveItemOnly() throws {
        for item in [SelectionItem.typedStation, .liveItem] {
            var (sources, trial) = try station(item)
            XCTAssertNotNil(sources.selectQuality(try quality(high, in: sources), in: trial, stationID: "station"))
            XCTAssertNotNil(sources.select(try entry(format, in: sources), playID: nil, position: 0))
            // Until the player reads the new source, the menu has no variants of the previous one.
            XCTAssertEqual(sources.selection(playID: nil, language: "en")?.qualityEntries, [])
            let next = sources.playback(masterURL: format.sources[0], variants: [high, low])
            XCTAssertEqual(next?.variant, item == .typedStation ? high : low)
        }
    }

    func testASeparateAudioPlaylistGivesTheMasterURLAndAMaximum() throws {
        var (sources, _) = try station(.liveItem)
        var video = low
        video.separateAudio = true
        let playback = try XCTUnwrap(sources.playback(masterURL: main.sources[0], variants: [video]))
        XCTAssertEqual(playback.url, main.sources.first)
        XCTAssertEqual(playback.maximumBitrate, 52_800)
    }

    /// A station that plays `main` with the variants `high` and `low`. `low` is the usual quality.
    private func station(
        _ item: SelectionItem, stored: Int64? = nil, candidates: [MediaCandidate]? = nil
    ) throws -> (PlayerSources, SourceTrial) {
        var sources = PlayerSources()
        sources.begin(item: item, candidates: candidates ?? [main, format], versions: [],
                      storedBandwidth: stored, usualMaximum: 64_000)
        let trial = sources.usualTrial()
        let first = try XCTUnwrap(TrackSources.start(trial))
        _ = sources.playback(masterURL: first.urlText, variants: [high, low])
        sources.started(first)
        return (sources, trial)
    }

    private func quality(_ variant: HlsVariant?, in sources: PlayerSources) throws -> QualityEntry {
        try XCTUnwrap(sources.selection(playID: nil, language: "en")?.qualityEntries.first { $0.variant == variant })
    }

    func testDownloadedFileHasNoCurrentEntry() throws {
        let sources = makeSources()
        let selection = try XCTUnwrap(sources.selection(playID: nil, language: "en"))
        XCTAssertTrue(selection.showsControl)
        XCTAssertNil(selection.currentLabel)
        XCTAssertFalse(selection.entries.contains(where: \.isCurrent))
    }

    private func makeSources(item: SelectionItem = .track) -> PlayerSources {
        var sources = PlayerSources()
        sources.begin(item: item, candidates: [main, format], versions: [version, otherVersion])
        return sources
    }

    private func entry(_ candidate: MediaCandidate, in sources: PlayerSources) throws -> SourceEntry {
        try XCTUnwrap(sources.selection(playID: nil, language: "en")?.entries.first { $0.candidate == candidate })
    }
}
