import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// Task boost-pairing-task-002: before the first ICY text, the boost model gets the relay track of the screen.
/// `TrackInfoModel.updateLines` gives `DisplaySession.view().relayTrack` to `BoostModel.selectedTrack`.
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

    private func session(block: String, artist: String, title: String) -> DisplaySession {
        let session = DisplaySession(event: nil)
        let json = """
        {"track":{"artist":"\(artist)","title":"\(title)",
        "value":{"eventGuid":"event-guid","blockGuid":"\(block)"}}}
        """
        _ = session.update(event: .relay(update: .snapshot(value: Data(json.utf8)), bufferedAheadSeconds: 0))
        return session
    }

    func testWithoutIcyThePayableRelayTrackIsTheBoostTarget() throws {
        let session = session(block: "song-block", artist: "Anni Powell", title: "Beyond the Hills")
        let selected = try XCTUnwrap(session.view().relayTrack)
        XCTAssertEqual(try pairing(payableJSON).payload(for: selected)?.blockGuid, "song-block")
    }

    func testWithoutIcyTheDeadBlockIsNoBoostTarget() throws {
        let session = session(block: "dead-block", artist: "HeyCitizen", title: "Station Jingle")
        let selected = try XCTUnwrap(session.view().relayTrack)
        XCTAssertNil(try pairing(payableJSON, deadJSON).payload(for: selected))
    }

    func testRelayTracksBeforeTheFirstIcyTextStartNoAutoBoost() {
        var trigger = BoostTrigger()
        XCTAssertNil(trigger.selectedTrack(track(block: "song-block"), at: 0))
        XCTAssertNil(trigger.selectedTrack(track(block: "next-block"), at: 200))
        // The first ICY text starts no candidate (ADR 0047 trigger rule 1), so no boost follows.
        XCTAssertNil(trigger.receiveIcyText("Anni Powell - Beyond the Hills", track: track(block: "next-block"), at: 210))
        XCTAssertNil(trigger.selectedTrack(track(block: "third-block"), at: 400))
    }
}
