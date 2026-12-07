import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0028: the station title and image from the dead block payload.
/// The payloads copy the relay event of the HeyCitizen test station on 2026-11-24.
final class StationIdentityTests: XCTestCase {
    private let stationImage = "https://music.cancelbandcamp.com/TestAlbum/test/Gigachad-Transparent-small.png"

    private func deadJSON(title: String, image: String?) -> String {
        let imageField = image.map { "\"image\": \"\($0)\"," } ?? ""
        return """
        {
            "title": "\(title)", \(imageField)
            "eventGuid": "event-guid",
            "blockGuid": "dead-block",
            "value": {
                "model": { "type": "lightning", "method": "lnaddress" },
                "destinations": [{ "type": "lnaddress", "address": "no-v4v-track@example.invalid", "split": "100" }]
            }
        }
        """
    }

    private let songJSON = """
    {
        "title": "Empath Eyes - Apathy",
        "image": "https://music.behindthesch3m3s.com/wp-content/uploads/Empath%20Eyes/Echo%20Chamber/Empath%20Eyes%20Echo%20Chamber.jpg",
        "eventGuid": "event-guid",
        "blockGuid": "song-block",
        "value": { "destinations": [{ "type": "lnaddress", "address": "anni@getalby.com", "split": 100 }] }
    }
    """

    private func payload(_ json: String) throws -> RelayValuePayload {
        try XCTUnwrap(decodeLiveValue(body: Data(json.utf8)))
    }

    func testTheDeadBlockGivesTheStationTitleAndImage() throws {
        let dead = try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage))
        XCTAssertTrue(dead.isDeadBlock)
        XCTAssertFalse(dead.isPayable)
        XCTAssertEqual(
            StationIdentity(dead),
            StationIdentity(title: "HeyCitizen Test Stream", image: URL(string: stationImage))
        )
        XCTAssertEqual(StationIdentity(dead)?.artwork, .url(url: stationImage))
    }

    /// The dead block of the operator decision of 2026-11-24: zero destinations, and no feedGuid or itemGuid.
    func testADeadBlockWithNoDestinationsGivesTheStationAndIsNotPayable() throws {
        let json = """
        {
            "title": "HeyCitizen Test Stream",
            "image": "\(stationImage)",
            "eventGuid": "event-guid",
            "blockGuid": "dead-block",
            "value": { "model": { "type": "lightning", "method": "lnaddress" }, "destinations": [] }
        }
        """
        let dead = try payload(json)
        XCTAssertTrue(dead.isDeadBlock)
        XCTAssertFalse(dead.isPayable)
        XCTAssertEqual(
            StationIdentity(dead),
            StationIdentity(title: "HeyCitizen Test Stream", image: URL(string: stationImage))
        )
        var pairing = BoostPairing()
        pairing.receive(dead)
        let track = RelayTrackDisplay.fixture(
            artist: "", title: "HeyCitizen Test Stream", artwork: nil,
            value: RelayValueIdentity(eventGuid: "event-guid", blockGuid: "dead-block")
        )
        XCTAssertNil(pairing.payload(for: track))
    }

    func testTheDefaultDeadBlockTitleGivesNoStationTitle() throws {
        let dead = try payload(deadJSON(title: "No V4V track playing", image: nil))
        XCTAssertTrue(dead.isDeadBlock)
        XCTAssertEqual(StationIdentity(dead), StationIdentity(title: nil, image: nil))
    }

    func testAPayableBlockIsNoStationButKeepsItsImage() throws {
        let song = try payload(songJSON)
        XCTAssertFalse(song.isDeadBlock)
        XCTAssertNil(StationIdentity(song))
        XCTAssertEqual(song.image.flatMap { URL(string: $0)?.host }, "music.behindthesch3m3s.com")
    }

    func testABlockWithNoPayableDestinationAndNoReservedHostIsNoDeadBlock() throws {
        let json = """
        {
            "title": "Some Artist - Some Song",
            "eventGuid": "event-guid",
            "blockGuid": "song-block",
            "value": { "destinations": [{ "type": "lnaddress", "address": "nohost", "split": 100 }] }
        }
        """
        let song = try payload(json)
        XCTAssertFalse(song.isPayable)
        XCTAssertFalse(song.isDeadBlock)
        XCTAssertNil(StationIdentity(song))
    }

    func testOnlyAWebImageIsKept() throws {
        XCTAssertNil(try payload(deadJSON(title: "Station", image: "file:///etc/passwd")).image)
        XCTAssertNil(try payload(deadJSON(title: "Station", image: "not a url")).image)
        XCTAssertNil(try payload(deadJSON(title: "Station", image: nil)).image)
        XCTAssertNotNil(try payload(deadJSON(title: "Station", image: "http://example.org/a.png")).image)
    }

    func testTheDefaultLinesTakeTheStationTitle() {
        let station = StationIdentity(title: "HeyCitizen Test Stream", image: nil)
        let lines = TrackLines.select(relay: nil, icy: nil).withStation(station)
        XCTAssertEqual(lines.title, "HeyCitizen Test Stream")
        XCTAssertNil(lines.artist)
        XCTAssertNil(lines.artwork)
        XCTAssertEqual(lines.nowPlayingArtist, TrackLines.defaultNowPlayingArtist)
    }

    func testTrackLinesDoNotChange() {
        let station = StationIdentity(title: "HeyCitizen Test Stream", image: nil)
        let relay = RelayTrackDisplay.fixture(artist: "AzuraCast.com", title: "AzuraCast is Live!", artwork: nil, value: nil)
        let relayLines = TrackLines.select(relay: relay, icy: nil)
        XCTAssertEqual(relayLines.withStation(station), relayLines)
        let icyLines = TrackLines.select(relay: nil, icy: IcyTitle.parse("Empath Eyes - Apathy"))
        XCTAssertEqual(icyLines.withStation(station), icyLines)
    }

    func testNoStationTitleKeepsTheDefaultLines() {
        let lines = TrackLines.select(relay: nil, icy: nil)
        XCTAssertEqual(lines.withStation(nil), lines)
        XCTAssertEqual(lines.withStation(StationIdentity(title: nil, image: nil)), lines)
    }

    /// The jingle at 05:22 on 2026-11-24: an empty ICY text, then `{"track": null}`, then the dead block.
    func testAnEmptyIcyTextDuringAJingleShowsTheStationTitle() throws {
        var sync = IcySync()
        sync.receive(RelayTrackDisplay.fixture(artist: "Skatenigs", title: "PTSTD", artwork: nil, value: nil))
        sync.receiveIcyText("Skatenigs - PTSTD")
        sync.receiveIcyText("")
        sync.receive(nil)
        let station = StationIdentity(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)))
        XCTAssertEqual(sync.lines.withStation(station).title, "HeyCitizen Test Stream")
    }

    private func anni(block: String?) -> RelayTrackDisplay {
        RelayTrackDisplay.fixture(
            artist: "Anni Powell", title: "Beyond the Hills", artwork: .url(url: "https://example.org/anni.jpg"),
            value: block.map { RelayValueIdentity(eventGuid: "event-guid", blockGuid: $0) },
            songLine: "Anni Powell - Beyond the Hills"
        )
    }

    /// The jingle at 12:27:40 on 2026-11-24: the ICY text stays at the song, and the relay sends the song again
    /// with no value block for 24 s. Then the next song starts.
    func testAJingleWithNoTitleShowsTheStationLines() throws {
        let station = StationIdentity(title: "HeyCitizen Test Stream", image: URL(string: stationImage))
        var sync = IcySync()
        sync.receive(anni(block: nil))
        sync.receiveIcyText("Anni Powell - Beyond the Hills")
        // The new song starts with no value block. Its value block did not end, so the song lines stay.
        XCTAssertFalse(sync.valueEnded(sync.relayTrack))
        sync.receive(anni(block: "anni-block"))
        XCTAssertFalse(sync.valueEnded(sync.relayTrack))
        XCTAssertEqual(sync.lines.withStation(station, valueEnded: false).title, "Beyond the Hills")

        sync.receive(anni(block: nil))
        let valueEnded = sync.valueEnded(sync.relayTrack)
        XCTAssertTrue(valueEnded)
        let lines = sync.lines.withStation(station, valueEnded: valueEnded)
        XCTAssertEqual(lines, TrackLines(title: "HeyCitizen Test Stream", artist: nil, artwork: nil))

        let rods = RelayTrackDisplay.fixture(
            artist: "12 Rods", title: "Red", artwork: nil,
            value: RelayValueIdentity(eventGuid: "event-guid", blockGuid: "rods-block"), songLine: "12 Rods - Red"
        )
        sync.receiveIcyText("12 Rods - Red")
        sync.receive(rods)
        XCTAssertFalse(sync.valueEnded(sync.relayTrack))
        XCTAssertEqual(sync.lines.withStation(station, valueEnded: false).title, "Red")
    }

    func testAValueBlockAgainEndsTheJingleState() {
        var sync = IcySync()
        sync.receive(anni(block: "anni-block"))
        sync.receive(anni(block: nil))
        XCTAssertTrue(sync.valueEnded(anni(block: nil)))
        XCTAssertFalse(sync.valueEnded(anni(block: "anni-block")))
        sync.receive(anni(block: "anni-block-2"))
        XCTAssertFalse(sync.valueEnded(anni(block: nil)))
        sync.receive(anni(block: nil))
        sync.clearStates()
        XCTAssertFalse(sync.valueEnded(anni(block: nil)))
    }

    func testWithNoStationAnEndedValueKeepsTheSongLines() {
        let lines = TrackLines.select(relay: anni(block: nil), icy: nil)
        XCTAssertEqual(lines.withStation(nil, valueEnded: true), lines)
        let imageOnly = StationIdentity(title: nil, image: URL(string: stationImage))
        XCTAssertEqual(
            lines.withStation(imageOnly, valueEnded: true),
            TrackLines(title: TrackLines.defaultTitle, artist: nil, artwork: nil)
        )
    }

    /// ADR 0026 and ADR 0028: the title pairing finds the payload of the song that ended, so the manual target
    /// needs the value ended test. `BoostModel.updateManualTarget` applies it.
    func testTheTitlePairingStillFindsTheSongThatEnded() throws {
        let json = """
        {
            "title": "Anni Powell - Beyond the Hills",
            "eventGuid": "event-guid",
            "blockGuid": "anni-block",
            "value": { "destinations": [{ "type": "lnaddress", "address": "anni@getalby.com", "split": 100 }] }
        }
        """
        var pairing = BoostPairing()
        pairing.receive(try payload(json))
        pairing.receive(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)))
        XCTAssertEqual(pairing.payload(for: anni(block: nil))?.blockGuid, "anni-block")
    }

    private let anniPayloadJSON = """
    {
        "title": "Anni Powell - Beyond the Hills",
        "eventGuid": "event-guid",
        "blockGuid": "anni-block",
        "value": { "destinations": [{ "type": "lnaddress", "address": "anni@getalby.com", "split": 100 }] }
    }
    """

    /// Review of 713753d, item 1: the dead block payload arrives, and no display state with no value block follows.
    /// The current track is the song with its value block. ADR 0036 §Manual boost: the song keeps its manual target
    /// until the audio of the dead block plays. Then no manual target exists.
    func testTheDeadBlockPayloadAloneGivesNoManualTargetWhenItsAudioPlays() throws {
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        let song = anni(block: "anni-block")
        XCTAssertEqual(pairing.manualPayload(for: song, valueEnded: false)?.blockGuid, "anni-block")

        pairing.receive(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)), audioAt: 20)
        XCTAssertEqual(pairing.nextAudioTime, 20)
        pairing.hear(at: 19)
        XCTAssertFalse(pairing.deadBlockIsHeard)
        XCTAssertEqual(pairing.manualPayload(for: song, valueEnded: false)?.blockGuid, "anni-block")

        pairing.hear(at: 20)
        XCTAssertTrue(pairing.deadBlockIsHeard)
        XCTAssertNil(pairing.manualPayload(for: song, valueEnded: false))
        XCTAssertNil(pairing.manualPayload(for: anni(block: nil), valueEnded: false))
        // The auto-boost path keeps the payload of the song that ended.
        XCTAssertEqual(pairing.payload(for: song)?.blockGuid, "anni-block")
    }

    func testTheDeadBlockPayloadWithNoDestinationsGivesNoManualTarget() throws {
        let json = """
        {
            "title": "HeyCitizen Test Stream", "eventGuid": "event-guid", "blockGuid": "dead-block",
            "value": { "model": { "type": "lightning", "method": "lnaddress" }, "destinations": [] }
        }
        """
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(try payload(json))
        XCTAssertNil(pairing.manualPayload(for: anni(block: "anni-block"), valueEnded: false))
    }

    func testTheNextSongPayloadGivesTheManualTargetAgain() throws {
        let rodsJSON = """
        {
            "title": "12 Rods - Red", "eventGuid": "event-guid", "blockGuid": "rods-block",
            "value": { "destinations": [{ "type": "lnaddress", "address": "rods@getalby.com", "split": 100 }] }
        }
        """
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)))
        XCTAssertNil(pairing.manualPayload(for: anni(block: "anni-block"), valueEnded: false))
        pairing.receive(try payload(rodsJSON))
        let rods = RelayTrackDisplay.fixture(
            artist: "12 Rods", title: "Red", artwork: nil,
            value: RelayValueIdentity(eventGuid: "event-guid", blockGuid: "rods-block")
        )
        XCTAssertEqual(pairing.manualPayload(for: rods, valueEnded: false)?.blockGuid, "rods-block")
    }

    /// ADR 0036 §Manual boost, review of 2026-12-02: the payload of the next song arrives while the dead block waits.
    /// The jingle still stops a manual boost when its audio plays, and the next song gives the target when it plays.
    func testTheNextSongPayloadDoesNotCancelTheJingle() throws {
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)), audioAt: 20)
        pairing.receive(try payload(rodsJSON), audioAt: 25)
        pairing.hear(at: 10)
        XCTAssertEqual(pairing.manualPayload(for: anni(block: "anni-block"), valueEnded: false)?.blockGuid, "anni-block")
        pairing.hear(at: 20)
        XCTAssertNil(pairing.manualPayload(for: anni(block: "anni-block"), valueEnded: false))
        pairing.hear(at: 25)
        XCTAssertEqual(pairing.manualPayload(for: rods, valueEnded: false)?.blockGuid, "rods-block")
    }

    /// ADR 0035 §The HLS window, third review of 2026-12-02: a seek back from the jingle into the song gives the
    /// manual target again. A seek moves the position, so the dead block stops until its audio plays again.
    func testASeekEndsTheHeardDeadBlock() throws {
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)))
        XCTAssertTrue(pairing.deadBlockIsHeard)
        pairing.positionJumped()
        XCTAssertFalse(pairing.deadBlockIsHeard)
        XCTAssertEqual(pairing.manualPayload(for: anni(block: "anni-block"), valueEnded: false)?.blockGuid, "anni-block")
    }

    /// ADR 0035 §The HLS window item 10, third review of 2026-12-02: a new item after a pause plays at the start
    /// offset. A waiting payload gets its live time, and the heard payload stays.
    func testANewItemAfterAPauseGivesEachWaitingPayloadItsLiveTime() throws {
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)), audioAt: 80, liveAt: 130)
        XCTAssertEqual(pairing.nextAudioTime, 80)
        pairing.positionLost()
        XCTAssertEqual(pairing.nextAudioTime, 130)
        XCTAssertEqual(pairing.manualPayload(for: anni(block: "anni-block"), valueEnded: false)?.blockGuid, "anni-block")
        pairing.hear(at: 130)
        XCTAssertTrue(pairing.deadBlockIsHeard)
    }

    /// ADR 0036 §Manual boost, review of 2026-12-02: a repeat of a waiting payload, as from a snapshot after a
    /// reconnect, keeps the first audio time. It does not apply at once, and it does not move the time later.
    func testARepeatOfAWaitingDeadBlockKeepsItsFirstTime() throws {
        var pairing = BoostPairing()
        let dead = try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage))
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(dead, audioAt: 20)
        pairing.receive(dead, audioAt: 30)
        XCTAssertEqual(pairing.nextAudioTime, 20)
        pairing.hear(at: 15)
        XCTAssertFalse(pairing.deadBlockIsHeard)
        pairing.hear(at: 20)
        XCTAssertTrue(pairing.deadBlockIsHeard)
        XCTAssertNil(pairing.nextAudioTime)
    }

    /// ADR 0036 §Manual boost, second review of 2026-12-02: after a reconnect, the snapshot gives the current song,
    /// and the replay gives older payloads and then the current song again. The current song is heard last.
    func testAReplayAfterTheSnapshotKeepsTheCurrentSongHeard() throws {
        var pairing = BoostPairing()
        let dead = try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage))
        pairing.receive(try payload(rodsJSON), audioAt: 1)
        pairing.receive(dead, audioAt: 1)
        pairing.receive(try payload(rodsJSON), audioAt: 1)
        pairing.hear(at: 1)
        XCTAssertFalse(pairing.deadBlockIsHeard)
        XCTAssertEqual(pairing.manualPayload(for: rods, valueEnded: false)?.blockGuid, "rods-block")
    }

    /// ADR 0036 §Manual boost, second review of 2026-12-02: a second jingle with the same blockGuid arrives while the
    /// first one waits. Each jingle stops a manual boost when its audio plays.
    func testASecondJingleWhileTheFirstWaitsIsKept() throws {
        var pairing = BoostPairing()
        let dead = try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage))
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(dead, audioAt: 20)
        pairing.receive(try payload(rodsJSON), audioAt: 25)
        pairing.receive(dead, audioAt: 30)
        pairing.hear(at: 25)
        XCTAssertFalse(pairing.deadBlockIsHeard)
        pairing.hear(at: 30)
        XCTAssertTrue(pairing.deadBlockIsHeard)
    }

    /// ADR 0036 §Manual boost: the audio plays in the sequence of arrival. When a later payload gets an earlier time,
    /// for example after the buffer became shorter, the earlier payload played before it.
    func testALaterPayloadWithAnEarlierTimeEndsTheWaitOfTheEarlierPayload() throws {
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)), audioAt: 20)
        pairing.receive(try payload(rodsJSON), audioAt: 10)
        pairing.hear(at: 10)
        XCTAssertFalse(pairing.deadBlockIsHeard)
        XCTAssertNil(pairing.nextAudioTime)
        XCTAssertEqual(pairing.manualPayload(for: rods, valueEnded: false)?.blockGuid, "rods-block")
    }

    /// ADR 0036 §Manual boost, second review of 2026-12-02: the list of payloads has a capacity. When it removes the
    /// dead block that the listener hears, the dead block still stops a manual boost.
    func testTheHeardDeadBlockStaysWhenTheListRemovesIt() throws {
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        pairing.receive(try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage)))
        for index in 0..<BoostPairing.capacity {
            let json = """
            {
                "title": "Song \(index)", "eventGuid": "event-guid", "blockGuid": "block-\(index)",
                "value": { "destinations": [{ "type": "lnaddress", "address": "song@getalby.com", "split": 100 }] }
            }
            """
            pairing.receive(try payload(json), audioAt: 100)
        }
        pairing.receive(try payload(anniPayloadJSON), audioAt: 100)
        pairing.hear(at: 50)
        XCTAssertTrue(pairing.deadBlockIsHeard)
        XCTAssertNil(pairing.manualPayload(for: anni(block: "anni-block"), valueEnded: false))
    }

    /// ADR 0036 §Manual boost: a station can send the same dead block blockGuid at each jingle.
    /// The second jingle waits for its own audio.
    func testTheSameDeadBlockAtTheNextJingleWaitsForItsAudio() throws {
        var pairing = BoostPairing()
        let dead = try payload(deadJSON(title: "HeyCitizen Test Stream", image: stationImage))
        pairing.receive(dead)
        XCTAssertTrue(pairing.deadBlockIsHeard)
        pairing.receive(try payload(anniPayloadJSON), audioAt: 10)
        pairing.receive(dead, audioAt: 30)
        pairing.hear(at: 10)
        XCTAssertFalse(pairing.deadBlockIsHeard)
        XCTAssertEqual(pairing.manualPayload(for: anni(block: "anni-block"), valueEnded: false)?.blockGuid, "anni-block")
        pairing.hear(at: 30)
        XCTAssertTrue(pairing.deadBlockIsHeard)
    }

    private let rodsJSON = """
    {
        "title": "12 Rods - Red", "eventGuid": "event-guid", "blockGuid": "rods-block",
        "value": { "destinations": [{ "type": "lnaddress", "address": "rods@getalby.com", "split": 100 }] }
    }
    """

    private let rods = RelayTrackDisplay.fixture(
        artist: "12 Rods", title: "Red", artwork: nil,
        value: RelayValueIdentity(eventGuid: "event-guid", blockGuid: "rods-block")
    )

    /// Review of 713753d, item 1 with the display state: the value block ended, so no manual target exists,
    /// also while the payload of the song is the newest.
    func testAnEndedValueGivesNoManualTarget() throws {
        var pairing = BoostPairing()
        pairing.receive(try payload(anniPayloadJSON))
        XCTAssertNil(pairing.manualPayload(for: anni(block: nil), valueEnded: true))
    }

    /// Review of 713753d, item 4: a different ICY text clears the ended value blocks of earlier songs.
    func testADifferentIcyTextClearsTheEndedValueBlocks() {
        var sync = IcySync()
        sync.receiveIcyText("Anni Powell - Beyond the Hills")
        sync.receive(anni(block: "anni-block"))
        sync.receive(anni(block: nil))
        XCTAssertTrue(sync.valueEnded(sync.relayTrack))
        // The same text again, as in each HLS segment, keeps the condition.
        sync.receiveIcyText("Anni Powell - Beyond the Hills")
        XCTAssertTrue(sync.valueEnded(sync.relayTrack))
        sync.receiveIcyText("12 Rods - Red")
        sync.receiveIcyText("Anni Powell - Beyond the Hills")
        XCTAssertFalse(sync.valueEnded(sync.relayTrack))
    }
}
