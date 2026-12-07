import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// Task boost-pairing-task-002: before the first ICY text, the boost model gets the relay track of the screen.
/// `TrackInfoModel.updateLines` gives `IcySync.trackWithoutIcy(timedTrack:)` to `BoostModel.selectedTrack`.
/// `BoostModel` sets the manual target when `BoostPairing.payload(for:)` gives a payload.
final class BoostBeforeIcyTests: XCTestCase {
    private let payableJSON = """
    {
        "title": "Anni Powell - Beyond the Hills",
        "eventGuid": "event-guid",
        "blockGuid": "song-block",
        "value": { "destinations": [{ "type": "lnaddress", "address": "anni@getalby.com", "split": 100 }] }
    }
    """

    private let deadJSON = """
    {
        "title": "HeyCitizen Test Stream",
        "eventGuid": "event-guid",
        "blockGuid": "dead-block",
        "value": {
            "model": { "type": "lightning", "method": "lnaddress" },
            "destinations": [{ "type": "lnaddress", "address": "no-v4v-track@example.invalid", "split": "100" }]
        }
    }
    """

    private func pairing(_ jsons: String...) throws -> BoostPairing {
        var pairing = BoostPairing()
        for json in jsons {
            pairing.receive(try XCTUnwrap(decodeLiveValue(body: Data(json.utf8))))
        }
        return pairing
    }

    private func track(block: String) -> RelayTrackDisplay {
        RelayTrackDisplay.fixture(
            artist: "Anni Powell", title: "Beyond the Hills", artwork: nil,
            value: RelayValueIdentity(eventGuid: "event-guid", blockGuid: block)
        )
    }

    func testWithoutIcyThePayableRelayTrackIsTheBoostTarget() throws {
        let sync = IcySync()
        let relay = track(block: "song-block")
        _ = sync.receive(track: relay, holdValueEnd: false)

        let selected = sync.trackWithoutIcy(timedTrack: relay)
        XCTAssertFalse(sync.hasIcy())
        XCTAssertEqual(selected, relay)
        XCTAssertEqual(try pairing(payableJSON).payload(for: try XCTUnwrap(selected))?.blockGuid, "song-block")
    }

    func testWithoutIcyTheDeadBlockIsNoBoostTarget() throws {
        let sync = IcySync()
        let relay = RelayTrackDisplay.fixture(
            artist: "HeyCitizen", title: "Station Jingle", artwork: nil,
            value: RelayValueIdentity(eventGuid: "event-guid", blockGuid: "dead-block")
        )
        _ = sync.receive(track: relay, holdValueEnd: false)

        let selected = try XCTUnwrap(sync.trackWithoutIcy(timedTrack: relay))
        XCTAssertNil(try pairing(payableJSON, deadJSON).payload(for: selected))
    }

    func testWithIcyTheTrackThatTheIcyTextSelectsWins() {
        let sync = IcySync()
        let relay = track(block: "song-block")
        _ = sync.receive(track: relay, holdValueEnd: false)
        sync.receiveIcyText(icy: IcyText(text: "Other Artist - Other Song", titleAlone: nil, segmentFrame: nil))

        XCTAssertNil(sync.trackWithoutIcy(timedTrack: relay))
        sync.receiveIcyText(icy: IcyText(text: "Anni Powell - Beyond the Hills", titleAlone: nil, segmentFrame: nil))
        XCTAssertEqual(sync.trackWithoutIcy(timedTrack: nil), relay)
    }

    func testRelayTracksBeforeTheFirstIcyTextStartNoAutoBoost() {
        var trigger = BoostTrigger()
        XCTAssertNil(trigger.selectedTrack(track(block: "song-block"), at: 0))
        XCTAssertNil(trigger.selectedTrack(track(block: "next-block"), at: 200))
        // The first ICY text starts no candidate (ADR 0036 trigger rule 1), so no boost follows.
        XCTAssertNil(trigger.receiveIcyText("Anni Powell - Beyond the Hills", track: track(block: "next-block"), at: 210))
        XCTAssertNil(trigger.selectedTrack(track(block: "third-block"), at: 400))
    }
}
