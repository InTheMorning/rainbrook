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


    func testQueueSongUsesQueueIdentityWithoutValue() {
        let item = QueueItem(feedGuid: "queue-feed", trackGuid: "queue-track", title: "Queue song",
                             audioURL: URL(string: "https://example.com/song.mp3")!)
        XCTAssertEqual(TrackActions.Song.select(queue: item, title: "Old title", payload: nil),
                       TrackActions.Song(feedGuid: "queue-feed", itemGuid: "queue-track", title: "Queue song"))
    }

    func testLiveSongUsesManualPayloadAndShownTitle() {
        var payload = payablePayload(blockGuid: "block-a")
        payload.feedGuid = "song-feed"
        payload.itemGuid = "song-item"
        payload.title = "Payload title"
        let pairing = BoostPairing()
        pairing.receive(payload: payload, audioAt: nil, liveAt: nil)
        let actions = TrackActions(track: track(blockGuid: "block-a"), valueEnded: false, pairing: pairing)
        XCTAssertEqual(actions.song, TrackActions.Song(feedGuid: "song-feed", itemGuid: "song-item", title: "Song"))
        XCTAssertNil(TrackActions(track: track(blockGuid: "block-a"), valueEnded: true, pairing: pairing).song)
        var deadBlock = payload
        deadBlock.blockGuid = "dead"
        deadBlock.isDeadBlock = true
        pairing.receive(payload: deadBlock, audioAt: nil, liveAt: nil)
        XCTAssertNil(TrackActions(track: track(blockGuid: "block-a"), valueEnded: false, pairing: pairing).song)
    }

    func testLiveSongNeedsBothNonemptyGUIDsAndPayload() {
        var payload = payablePayload(blockGuid: "block-a")
        for (feed, item) in [("f", nil), (nil, "i"), ("f", ""), ("", "i")] as [(String?, String?)] {
            payload.feedGuid = feed
            payload.itemGuid = item
            let pairing = BoostPairing()
            pairing.receive(payload: payload, audioAt: nil, liveAt: nil)
            XCTAssertNil(TrackActions(track: track(blockGuid: "block-a"), valueEnded: false, pairing: pairing).song)
        }
        XCTAssertNil(TrackActions.Song.select(queue: nil, title: "ICY song", payload: nil))
        XCTAssertNil(TrackActions(track: track(blockGuid: "missing"), valueEnded: false, pairing: BoostPairing()).song)
        XCTAssertNil(TrackActions.none.song)
    }

    func testRoutesWithNoFundingGiveBoostOnAndSupportLinksOff() {
        let pairing = BoostPairing()
        pairing.receive(payload: payablePayload(blockGuid: "block-a"), audioAt: nil, liveAt: nil)

        let actions = TrackActions(track: track(blockGuid: "block-a"), valueEnded: false, pairing: pairing)

        XCTAssertTrue(actions.isBoostActive)
        XCTAssertFalse(actions.isSupportLinksActive)
    }

    func testFundingWithNoPayableRoutesGivesSupportLinksOnAndBoostOff() {
        let pairing = BoostPairing()
        pairing.receive(payload: payablePayload(blockGuid: "block-b", payable: false), audioAt: nil, liveAt: nil)

        let actions = TrackActions(
            track: track(blockGuid: "block-b", funding: [link]), valueEnded: false, pairing: pairing
        )

        XCTAssertFalse(actions.isBoostActive)
        XCTAssertTrue(actions.isSupportLinksActive)
        XCTAssertEqual(actions.supportLinks, [link])
    }

    func testTrackChangeChangesBothStatesInOneValue() {
        // The pairing gets the value block of the second track after the first track.
        let pairing = BoostPairing()
        pairing.receive(payload: payablePayload(blockGuid: "block-a"), audioAt: nil, liveAt: nil)
        let first = TrackActions(track: track(blockGuid: "block-a"), valueEnded: false, pairing: pairing)

        pairing.receive(payload: payablePayload(blockGuid: "block-b", payable: false), audioAt: nil, liveAt: nil)
        let second = TrackActions(
            track: track(blockGuid: "block-b", funding: [link]), valueEnded: false, pairing: pairing
        )

        XCTAssertEqual([first.isBoostActive, first.isSupportLinksActive], [true, false])
        XCTAssertEqual([second.isBoostActive, second.isSupportLinksActive], [false, true])
        XCTAssertEqual(second.boostTarget, nil)
    }

    func testEndedValueBlockTurnsOffBothButtons() {
        let pairing = BoostPairing()
        pairing.receive(payload: payablePayload(blockGuid: "block-a"), audioAt: nil, liveAt: nil)

        let actions = TrackActions(
            track: track(blockGuid: "block-a", funding: [link]), valueEnded: true, pairing: pairing
        )

        XCTAssertFalse(actions.isBoostActive)
        XCTAssertFalse(actions.isSupportLinksActive)
    }

    /// ADR 0047 §Manual boost: a queue track with a payable value has a manual target.
    /// The input is the musicindex track of the fixture, through the map of the app and the crate.
    /// ADR 0047 §Manual boost: a queue track with no payable value, or with no value yet, has no manual target.
    func testNoTrackGivesBothButtonsOff() {
        XCTAssertFalse(TrackActions.none.isBoostActive)
        XCTAssertFalse(TrackActions.none.isSupportLinksActive)
    }
}
