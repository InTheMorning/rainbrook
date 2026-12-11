import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class PlayerScreenModelTests: XCTestCase {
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
