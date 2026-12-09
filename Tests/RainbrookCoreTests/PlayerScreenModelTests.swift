import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class PlayerScreenModelTests: XCTestCase {
    func testLiveSourceNameWithShowTakesPriorityOverQueueAndStation() {
        let live = liveItem(feedTitle: "The Show")
        let name = PlayerScreenModel.sourceName(
            liveItem: live, queueContextTitle: "Release", stationName: "Station"
        )
        XCTAssertEqual(name.title, "The Show")
        XCTAssertEqual(name.subtitle, "Episode")
    }

    func testLiveSourceNameWithoutShowHasOnlyEpisode() {
        for show in [nil, ""] as [String?] {
            let name = PlayerScreenModel.sourceName(
                liveItem: liveItem(feedTitle: show), queueContextTitle: "Release", stationName: "Station"
            )
            XCTAssertEqual(name.title, "Episode")
            XCTAssertNil(name.subtitle)
        }
    }

    func testQueueSourceNameTakesPriorityOverStation() {
        let name = PlayerScreenModel.sourceName(
            liveItem: nil, queueContextTitle: "Release", stationName: "Station"
        )
        XCTAssertEqual(name.title, "Release")
        XCTAssertNil(name.subtitle)
    }

    func testStationSourceNameHasNoSubtitle() {
        let name = PlayerScreenModel.sourceName(liveItem: nil, queueContextTitle: nil, stationName: "Station")
        XCTAssertEqual(name.title, "Station")
        XCTAssertNil(name.subtitle)
    }

    func testMissingSourceNameUsesRainbrook() {
        for empty in [nil, ""] as [String?] {
            let name = PlayerScreenModel.sourceName(liveItem: nil, queueContextTitle: empty, stationName: empty)
            XCTAssertEqual(name.title, "Rainbrook")
            XCTAssertNil(name.subtitle)
        }
    }

    private func liveItem(feedTitle: String?) -> LiveTabRow {
        LiveTabRow(
            id: "live", section: .liveNow, feedGuid: "feed", title: "Episode", feedTitle: feedTitle,
            imageUrl: nil, scheduledStart: nil, scheduledEnd: nil,
            streamUrl: "https://example.org/live", liveValues: [], showsLiveDot: true, canPlay: true
        )
    }

    func testStoppedAndFailedStatesShowPlay() {
        for state in [PlaybackState.stopped, .failed("Error")] {
            XCTAssertEqual(PlayerScreenModel(state: state, hasSavedStream: true).control, .play)
        }
    }

    func testActiveStatesShowStop() {
        for state in [PlaybackState.connecting, .playing, .interrupted] {
            let model = PlayerScreenModel(state: state, hasSavedStream: true)
            XCTAssertEqual(model.control, .stop)
            XCTAssertTrue(model.isControlEnabled)
        }
    }

    func testPlayIsDisabledWithoutSavedStream() {
        let model = PlayerScreenModel(state: .stopped, hasSavedStream: false)
        XCTAssertEqual(model.control, .play)
        XCTAssertFalse(model.isControlEnabled)
        XCTAssertEqual(model.status, "Add a station in Settings")
    }

    func testFailedStateShowsErrorMessage() {
        let model = PlayerScreenModel(state: .failed("The stream ended."), hasSavedStream: true)
        XCTAssertEqual(model.status, "The stream ended.")
        XCTAssertTrue(model.isControlEnabled)
    }

    /// ADR 0014 §Player screen: no status while the app is stopped with a station, or plays.
    func testStoppedAndPlayingWithSavedStreamShowNoStatus() {
        XCTAssertNil(PlayerScreenModel(state: .playing, hasSavedStream: true).status)
        XCTAssertNil(PlayerScreenModel(state: .stopped, hasSavedStream: true).status)
    }

    func testInterruptedShowsStatus() {
        XCTAssertEqual(PlayerScreenModel(state: .interrupted, hasSavedStream: true).status, "Playback interrupted")
    }

    /// ADR 0021 §The status.
    func testDropWithNoPathShowsWaitingForNetwork() {
        let model = PlayerScreenModel(state: .connecting, hasSavedStream: true, waitingForNetwork: true)
        XCTAssertEqual(model.status, "Waiting for the network")
        XCTAssertEqual(model.control, .stop)
    }

    /// ADR 0014 §Player screen: the control pulses in place of a status text.
    func testConnectingWithPathShowsNoStatusAndPulses() {
        let model = PlayerScreenModel(state: .connecting, hasSavedStream: true, waitingForNetwork: false)
        XCTAssertNil(model.status)
        XCTAssertTrue(model.isConnecting)
    }

    func testConnectingWithNoPathDoesNotPulse() {
        XCTAssertFalse(PlayerScreenModel(state: .connecting, hasSavedStream: true, waitingForNetwork: true).isConnecting)
    }

    func testOtherStatesDoNotPulse() {
        for state in [PlaybackState.stopped, .playing, .paused, .interrupted, .failed("Error")] {
            XCTAssertFalse(PlayerScreenModel(state: state, hasSavedStream: true).isConnecting)
        }
    }

    func testPlayingIgnoresWaitingForNetwork() {
        let model = PlayerScreenModel(state: .playing, hasSavedStream: true, waitingForNetwork: true)
        XCTAssertNil(model.status)
    }

    // MARK: - ADR 0035 §Pause and Stop and §The HLS window

    private let hls = TransportModel(source: .hlsStation)
    /// The station of 2026-12-02: a window of 120 s, a target duration of 4 s and a buffer of 30 s.
    private let window = try! HlsWindow(start: 1000, liveEdge: 1120, targetDuration: 4, bufferSetting: 30)

    func testHLSStationShowsPauseWhilePlayingAndPlayWhilePaused() {
        XCTAssertEqual(PlayerScreenModel(state: .playing, hasSavedStream: true, transport: hls).control, .pause)
        XCTAssertEqual(PlayerScreenModel(state: .connecting, hasSavedStream: true, transport: hls).control, .pause)
        let paused = PlayerScreenModel(state: .paused, hasSavedStream: true, transport: hls)
        XCTAssertEqual(paused.control, .play)
        XCTAssertTrue(paused.isControlEnabled)
        XCTAssertNil(paused.status)
    }

    func testIcecastStationKeepsStop() {
        let model = PlayerScreenModel(state: .playing, hasSavedStream: true, transport: TransportModel(source: .icecastStation))
        XCTAssertEqual(model.control, .stop)
        XCTAssertNil(model.windowRow)
    }

    func testIcecastStationShowsNoWindowRowWithAWindow() {
        let model = PlayerScreenModel(
            state: .playing, hasSavedStream: true, transport: TransportModel(source: .icecastStation),
            window: window, position: 1090
        )
        XCTAssertNil(model.windowRow)
    }

    /// ADR 0035 §The HLS window item 1: no seek range gives no seek bar, no Back 15 s and no Go live.
    func testHLSStationWithNoSeekRangeShowsNoWindowRow() {
        XCTAssertNil(PlayerScreenModel(state: .playing, hasSavedStream: true, transport: hls).windowRow)
    }

    func testStoppedHLSStationShowsNoWindowRow() {
        let model = PlayerScreenModel(state: .stopped, hasSavedStream: true, transport: hls, window: window, position: 1090)
        XCTAssertNil(model.windowRow)
    }

    /// ADR 0035 §The HLS window item 8: at the Go live position, no distance and no Go live.
    func testWindowRowAtTheOffsetShowsNoDistance() {
        let row = PlayerScreenModel(state: .playing, hasSavedStream: true, transport: hls, window: window, position: 1090).windowRow
        XCTAssertNotNil(row)
        XCTAssertNil(row?.behindLive)
        XCTAssertFalse(row?.showsGoLive ?? true)
    }

    /// ADR 0035 §The HLS window item 8: the threshold is the offset of 30 s plus two target durations, 38 s.
    func testWindowRowBehindTheThresholdShowsDistanceAndGoLive() {
        let row = PlayerScreenModel(state: .paused, hasSavedStream: true, transport: hls, window: window, position: 1055).windowRow
        XCTAssertEqual(row?.behindLive, "1:05 behind live")
        XCTAssertEqual(row?.spokenBehindLive, "1 minute 5 seconds behind live")
        XCTAssertTrue(row?.showsGoLive ?? false)
    }

    /// ADR 0035 §The HLS window item 10: during a pause the position can leave the window. The bar stays at the start.
    func testPausedPositionBeforeTheWindowKeepsTheBarAtTheStart() {
        let row = PlayerScreenModel(state: .paused, hasSavedStream: true, transport: hls, window: window, position: 900).windowRow
        XCTAssertEqual(row?.barPosition, 1000)
        XCTAssertEqual(row?.behindLive, "3:40 behind live")
    }

    func testTrackSeekRowTimesAndFraction() {
        let row = PlayerScreenModel.SeekRow(positionSeconds: 65, durationSeconds: 200)
        XCTAssertEqual(row.elapsed, "1:05")
        XCTAssertEqual(row.remaining, "-2:15")
        XCTAssertEqual(row.spokenValue, "1 minute 5 seconds of 3 minutes 20 seconds")
        XCTAssertEqual(row.fraction, 0.325, accuracy: 0.000001)
        XCTAssertEqual(PlayerScreenModel.SeekRow(positionSeconds: 0, durationSeconds: 200).elapsed, "0:00")
        let end = PlayerScreenModel.SeekRow(positionSeconds: 250, durationSeconds: 200)
        XCTAssertEqual(end.fraction, 1)
        XCTAssertEqual(end.remaining, "-0:00")
        let hour = PlayerScreenModel.SeekRow(positionSeconds: 3665, durationSeconds: 7400)
        XCTAssertEqual(hour.elapsed, "1:01:05")
        XCTAssertEqual(hour.remaining, "-1:02:15")
    }

    func testTrackSeekRowClampsInvalidTimes() {
        for duration in [Double.nan, .infinity, -1, 0] {
            let row = PlayerScreenModel.SeekRow(positionSeconds: 65, durationSeconds: duration)
            XCTAssertEqual(row.fraction, 0)
            XCTAssertEqual(row.elapsed, "0:00")
            XCTAssertEqual(row.remaining, "-0:00")
        }
        for position in [Double.nan, .infinity, -10] {
            XCTAssertEqual(PlayerScreenModel.SeekRow(positionSeconds: position, durationSeconds: 200).fraction, 0)
        }
    }

    func testOnlyTrackWithDurationShowsSeekRow() {
        for source in [TransportModel.Source.icecastStation, .hlsStation, .track] {
            for state in [PlaybackState.stopped, .playing, .paused] {
                let model = PlayerScreenModel(
                    state: state, hasSavedStream: false, transport: TransportModel(source: source),
                    position: 65, durationSeconds: 200
                )
                XCTAssertEqual(model.seekRow != nil, source == .track)
                if source == .track {
                    XCTAssertTrue(model.isControlEnabled)
                    XCTAssertNil(model.status)
                    XCTAssertEqual(model.control, state == .playing ? .pause : .play)
                }
            }
        }
        for duration in [nil, Double.nan, .infinity, -1, 0] as [Double?] {
            let model = PlayerScreenModel(
                state: .playing, hasSavedStream: true, transport: TransportModel(source: .track),
                durationSeconds: duration
            )
            XCTAssertNil(model.seekRow)
        }
    }

    // MARK: - ADR 0031 §The button states

    private func payablePayload(blockGuid: String, payable: Bool = true) -> RelayValuePayload {
        let destinations = payable
            ? #"[{ "type": "lnaddress", "address": "name@merchant.io", "split": 100 }]"#
            : "[]"
        let json = """
        {
            "title": "Song",
            "eventGuid": "event-guid",
            "blockGuid": "\(blockGuid)",
            "value": { "destinations": \(destinations) }
        }
        """
        return try! decodeLiveValue(body: Data(json.utf8))!
    }

    private func track(blockGuid: String, funding: [RelaySupportLink] = []) -> RelayTrackDisplay {
        RelayTrackDisplay.fixture(
            artist: "Artist", title: "Song", artwork: nil,
            value: RelayValueIdentity(eventGuid: "event-guid", blockGuid: blockGuid),
            funding: funding
        )
    }

    private let link = RelaySupportLink(url: "https://host.example/support", label: "Support", shownText: "Support")

    func testRoutesWithNoFundingGiveBoostOnAndSupportLinksOff() {
        var pairing = BoostPairing()
        pairing.receive(payablePayload(blockGuid: "block-a"))

        let actions = TrackActions(track: track(blockGuid: "block-a"), valueEnded: false, pairing: pairing)

        XCTAssertTrue(actions.isBoostActive)
        XCTAssertFalse(actions.isSupportLinksActive)
    }

    func testFundingWithNoPayableRoutesGivesSupportLinksOnAndBoostOff() {
        var pairing = BoostPairing()
        pairing.receive(payablePayload(blockGuid: "block-b", payable: false))

        let actions = TrackActions(
            track: track(blockGuid: "block-b", funding: [link]), valueEnded: false, pairing: pairing
        )

        XCTAssertFalse(actions.isBoostActive)
        XCTAssertTrue(actions.isSupportLinksActive)
        XCTAssertEqual(actions.supportLinks, [link])
    }

    func testTrackChangeChangesBothStatesInOneValue() {
        // The pairing gets the value block of the second track after the first track.
        var pairing = BoostPairing()
        pairing.receive(payablePayload(blockGuid: "block-a"))
        let first = TrackActions(track: track(blockGuid: "block-a"), valueEnded: false, pairing: pairing)

        pairing.receive(payablePayload(blockGuid: "block-b", payable: false))
        let second = TrackActions(
            track: track(blockGuid: "block-b", funding: [link]), valueEnded: false, pairing: pairing
        )

        XCTAssertEqual([first.isBoostActive, first.isSupportLinksActive], [true, false])
        XCTAssertEqual([second.isBoostActive, second.isSupportLinksActive], [false, true])
        XCTAssertEqual(second.boostTarget, nil)
    }

    func testEndedValueBlockTurnsOffBothButtons() {
        var pairing = BoostPairing()
        pairing.receive(payablePayload(blockGuid: "block-a"))

        let actions = TrackActions(
            track: track(blockGuid: "block-a", funding: [link]), valueEnded: true, pairing: pairing
        )

        XCTAssertFalse(actions.isBoostActive)
        XCTAssertFalse(actions.isSupportLinksActive)
    }

    /// ADR 0047 §Manual boost: a queue track with a payable value has a manual target.
    /// The input is the musicindex track of the fixture, through the map of the app and the crate.
    func testOnDemandPlayWithPayableValueGivesBoostOn() throws {
        let url = try XCTUnwrap(Bundle.module.url(
            forResource: "track-payment-routes", withExtension: "json", subdirectory: "Vectors/musicindex"
        ))
        let track = try JSONDecoder().decode(MusicIndexObject<TrackResponse>.self, from: Data(contentsOf: url)).data
        let payload = try XCTUnwrap(onDemandPayload(play: track.valuePlay(playID: UUID())))

        let actions = TrackActions(onDemandTitle: "The Platform", artist: "HeyCitizen", payload: payload)

        XCTAssertTrue(actions.isBoostActive)
        XCTAssertEqual(
            actions.boostTarget, .onDemand(title: "The Platform", artist: "HeyCitizen", payload: payload)
        )
        XCTAssertFalse(actions.isSupportLinksActive)
    }

    /// ADR 0047 §Manual boost: a queue track with no payable value, or with no value yet, has no manual target.
    func testOnDemandPlayWithNoPayableValueGivesBoostOff() {
        let unpayable = payablePayload(blockGuid: "block-c", payable: false)

        XCTAssertFalse(TrackActions(onDemandTitle: "Song", artist: nil, payload: unpayable).isBoostActive)
        XCTAssertFalse(TrackActions(onDemandTitle: "Song", artist: nil, payload: nil).isBoostActive)
    }

    func testNoTrackGivesBothButtonsOff() {
        XCTAssertFalse(TrackActions.none.isBoostActive)
        XCTAssertFalse(TrackActions.none.isSupportLinksActive)
    }
}
