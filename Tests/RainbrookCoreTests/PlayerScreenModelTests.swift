import Foundation
import XCTest
@testable import RainbrookCore

final class PlayerScreenModelTests: XCTestCase {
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
        for state in [PlaybackState.stopped, .playing, .interrupted, .failed("Error")] {
            XCTAssertFalse(PlayerScreenModel(state: state, hasSavedStream: true).isConnecting)
        }
    }

    func testPlayingIgnoresWaitingForNetwork() {
        let model = PlayerScreenModel(state: .playing, hasSavedStream: true, waitingForNetwork: true)
        XCTAssertNil(model.status)
    }

    // MARK: - ADR 0031 §The button states

    private func payablePayload(blockGuid: String, payable: Bool = true) -> LiveValuePayload {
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
        return try! LiveValuePayload.decode(Data(json.utf8))!
    }

    private func track(blockGuid: String, funding: [TrackDisplay.SupportLink] = []) -> TrackDisplay {
        TrackDisplay(
            artist: "Artist", title: "Song", artwork: nil,
            value: TrackDisplay.ValueIdentity(eventGuid: "event-guid", blockGuid: blockGuid),
            funding: funding
        )
    }

    private let link = TrackDisplay.SupportLink(url: URL(string: "https://host.example/support")!, label: "Support")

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

    func testNoTrackGivesBothButtonsOff() {
        XCTAssertFalse(TrackActions.none.isBoostActive)
        XCTAssertFalse(TrackActions.none.isSupportLinksActive)
    }
}
