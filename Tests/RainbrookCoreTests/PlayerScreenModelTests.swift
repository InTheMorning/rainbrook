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


    /// ADR 0047 §Manual boost: Send pays the track for which the sheet opened, after nine more payloads.
    func testKeptManualTargetPaysItsPayloadAfterNineMorePayloads() {
        let pairing = BoostPairing()
        let payload = payablePayload(blockGuid: "block-a")
        pairing.receive(payload: payload, audioAt: nil, liveAt: nil)
        let target = ManualBoostTarget.station(track: track(blockGuid: "block-a"))
        let kept = KeptManualTarget(target: target, pairing: pairing)
        XCTAssertEqual(kept.stationPayload, payload)

        for index in 1...9 {
            pairing.receive(payload: payablePayload(blockGuid: "block-\(index)"), audioAt: nil, liveAt: nil)
        }

        // The pairing no longer has the payload of the target.
        XCTAssertNil(pairing.payload(track: track(blockGuid: "block-a")))
        XCTAssertEqual(boostDecideManual(amountSats: 100, target: target, pairing: pairing), .skip(reason: .noPayload))
        guard case .pay(let paid, let parts) = boostDecideManual(
            amountSats: 100, target: kept.decisionTarget, pairing: pairing
        ) else { return XCTFail("The kept target must pay") }
        XCTAssertEqual(paid.blockGuid, "block-a")
        XCTAssertEqual(parts.count, 1)
        XCTAssertEqual(kept.decisionTarget?.title, target.title)
        XCTAssertEqual(kept.decisionTarget?.artist, target.artist)
    }

    func testKeptManualTargetWithoutPayloadReadsThePairing() {
        let pairing = BoostPairing()
        let target = ManualBoostTarget.station(track: track(blockGuid: "block-a"))
        let kept = KeptManualTarget(target: target, pairing: pairing)
        XCTAssertNil(kept.stationPayload)
        XCTAssertEqual(kept.decisionTarget, target)
        XCTAssertNil(KeptManualTarget(target: nil, pairing: pairing).decisionTarget)
    }

    func testQueueSongUsesQueueIdentityWithoutValue() {
        let item = QueueItem(group: .music, feedGuid: "queue-feed", trackGuid: "queue-track", title: "Queue song",
                             audioURL: URL(string: "https://example.com/song.mp3")!)
        XCTAssertEqual(trackSongSelect(queue: item, title: "Old title", payload: nil),
                       TrackSong(feedGuid: "queue-feed", itemGuid: "queue-track", title: "Queue song", group: .music))
    }

    func testLiveSongUsesManualPayloadAndShownTitle() {
        var payload = payablePayload(blockGuid: "block-a")
        payload.feedGuid = "song-feed"
        payload.itemGuid = "song-item"
        payload.title = "Payload title"
        let pairing = BoostPairing()
        pairing.receive(payload: payload, audioAt: nil, liveAt: nil)
        let actions = TrackActions(track: track(blockGuid: "block-a"), valueEnded: false, pairing: pairing)
        XCTAssertEqual(actions.song, TrackSong(feedGuid: "song-feed", itemGuid: "song-item", title: "Song", group: .music))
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
        XCTAssertNil(trackSongSelect(queue: nil, title: "ICY song", payload: nil))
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
    /// Rainbrook ADR 0031 item 17: the crate gives the support links (musicindex ADR 0117 R-CORE-1). TrackActions gives
    /// the inputs: a station play gives its relay track and the value end, and a queue play gives no track.
    func testTrackActionsGiveTheInputsOfTheSupportLinksCall() {
        let pairing = BoostPairing()
        let linked = track(blockGuid: "block-a", funding: [link])
        for ended in [false, true] {
            XCTAssertEqual(TrackActions(track: linked, valueEnded: ended, pairing: pairing).supportLinks,
                           infoMenuSupportLinks(queuePlay: false, track: linked, valueEnded: ended))
        }
        XCTAssertEqual(TrackActions(track: linked, valueEnded: false, pairing: pairing).supportLinks, [link])
        XCTAssertEqual(TrackActions(track: nil, valueEnded: false, pairing: pairing).supportLinks,
                       infoMenuSupportLinks(queuePlay: false, track: nil, valueEnded: false))
        let queue = TrackActions(onDemandTarget: nil)
        XCTAssertEqual(queue.supportLinks, infoMenuSupportLinks(queuePlay: true, track: nil, valueEnded: false))
        XCTAssertEqual(infoMenuSupportLinks(queuePlay: true, track: linked, valueEnded: false), [],
                       "A queue play gives no support links.")
    }

    /// ADR 0047 §Manual boost: a play with a payload that has no payable destination has no manual target.
    /// BoostPlayValues gives the target (musicindex ADR 0117 R-CORE-1), and TrackActions takes it.
    func testAPlayWithNoPayableDestinationHasNoManualTarget() {
        let feed = PlayFeed(title: "Feed", websiteUrl: nil, npub: nil, feedUrl: nil)
        let values = BoostPlayValues()
        XCTAssertTrue(values.start(playId: "unpayable"))
        XCTAssertTrue(values.readFeed(playId: "unpayable", feedGuid: "f", itemTitle: "Song", feed: feed,
                                      payload: payablePayload(blockGuid: "block-a", payable: false)))
        XCTAssertEqual(values.hasValue(playId: "unpayable"), true)
        let none = values.manualTarget(playId: "unpayable", title: "Song", artist: "Artist")
        XCTAssertNil(none)
        XCTAssertNil(TrackActions(onDemandTarget: none).boostTarget)
        XCTAssertFalse(TrackActions(onDemandTarget: none).isBoostActive)

        let payable = payablePayload(blockGuid: "block-b")
        XCTAssertTrue(values.start(playId: "payable"))
        XCTAssertTrue(values.readFeed(playId: "payable", feedGuid: "f", itemTitle: "Song", feed: feed, payload: payable))
        let target = values.manualTarget(playId: "payable", title: "Song", artist: nil)
        XCTAssertEqual(target, .onDemand(title: "Song", artist: "", payload: payable))
        XCTAssertTrue(TrackActions(onDemandTarget: target).isBoostActive)
    }

    func testNoTrackGivesBothButtonsOff() {
        XCTAssertFalse(TrackActions.none.isBoostActive)
        XCTAssertFalse(TrackActions.none.isSupportLinksActive)
    }
}
