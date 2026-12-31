import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The tests of musicindex ADR 0146 §Acceptance Criteria for Rainbrook.
@MainActor
final class BoostShowStateTests: XCTestCase {
    private typealias Object = [String: Any]

    /// Counts the index reads of each feed GUID.
    private actor FeedReads {
        private(set) var guids: [String] = []
        func read(_ guid: String) -> PlayFeed? {
            guids.append(guid)
            return guid == "song-feed" ? BoostShowStateTests.songFeed : nil
        }
    }

    private nonisolated static let songFeed = PlayFeed(
        title: "Kurtisdrums", websiteUrl: nil, npub: nil, feedUrl: "https://feeds.example.org/kurtisdrums.xml"
    )

    private func payload(_ json: String) -> RelayValuePayload {
        try! decodeLiveValue(body: Data(json.utf8))!
    }

    private let showPayloadJSON = """
    { "title": "Homegrown Hits", "eventGuid": "event-1", "blockGuid": "block-0", "type": "podcast",
      "feedGuid": "show-feed", "itemGuid": "show-item", "value": { "destinations": [] } }
    """

    /// A song payload with no `podcastName`, as the Split Kit sends it.
    private let songPayloadJSON = """
    { "title": "Jeff Across The Street", "eventGuid": "event-1", "blockGuid": "block-1", "type": "music",
      "feedGuid": "song-feed", "itemGuid": "song-item",
      "value": { "destinations": [ { "type": "node", "address": "\(String(repeating: "a", count: 66))", "split": 100 } ] } }
    """

    private func record(
        _ payload: RelayValuePayload, context: BoostContext, appVersion: String? = nil
    ) throws -> Object {
        let part = BoostPart(destination: payload.destinations[0], msat: 1_000)
        let json = boostRecordJson(
            part: part, payload: payload, totalSats: 1,
            sender: BoostSender(message: nil, senderName: nil, appName: "Rainbrook", appVersion: appVersion),
            context: context
        )
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? Object)
    }

    /// ADR 0047 §The payment: a track has `ts`, `url` and `app_version`. Its record names no show, also when a stream
    /// had a show payload.
    func testTrackRecordHasThePositionTheFeedURLAndTheAppVersion() throws {
        let state = BoostShowState { _, _ in nil }
        state.receive(payload(showPayloadJSON))
        let destination = payload(songPayloadJSON).destinations[0]
        let track = try XCTUnwrap(onDemandPayload(play: RelayTrackPlay(
            title: "Jeff Across The Street", feedGuid: "song-feed", itemGuid: "song-item", feedTitle: "Kurtisdrums",
            playId: "play-1", destinations: [destination]
        )))
        state.keep(Self.songFeed, feedGuid: "song-feed")
        let object = try record(track, context: state.onDemandContext(
            action: .boost, uuid: "6F1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D", payload: track, show: nil, isPrivate: false,
            positionSeconds: 754.9
        ), appVersion: "0.1.0")
        let expected: Object = [
            "action": "boost", "app_name": "Rainbrook", "app_version": "0.1.0", "block_guid": "play:play-1",
            "episode": "Jeff Across The Street", "episode_guid": "song-item", "event_guid": "play-1",
            "guid": "song-feed", "podcast": "Kurtisdrums", "ts": 754,
            "url": "https://feeds.example.org/kurtisdrums.xml", "uuid": "6f1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d",
            "value_msat": 1_000, "value_msat_total": 1_000
        ]
        func text(_ value: Object) throws -> String {
            String(decoding: try JSONSerialization.data(withJSONObject: value, options: .sortedKeys), as: UTF8.self)
        }
        XCTAssertEqual(try text(object), try text(expected))
    }

    /// A private item can have the GUID of a public feed that the app knows. Its record names no feed URL
    /// (musicindex ADR 0124 R-PRIVATE-3 item 2), and a private key starts no read.
    func testAPrivateItemGivesNoFeedURL() async throws {
        let reads = FeedReads()
        let state = BoostShowState { guid, _ in await reads.read(guid) }
        state.keep(Self.songFeed, feedGuid: "song-feed")
        let song = payload(songPayloadJSON)
        let context = state.onDemandContext(
            action: .auto, uuid: "u", payload: song, show: nil, isPrivate: true, positionSeconds: 3
        )
        XCTAssertNil(context.feed)
        XCTAssertNil(try record(song, context: context)["url"])
        var local = song
        local.feedGuid = "private:1"
        state.readFeed(of: local)
        await state.readsEnded()
        let guids = await reads.guids
        XCTAssertEqual(guids, [])
    }

    /// The record of a song names the feed of the song. A boost before the end of the read has no URL.
    func testASongInAnEpisodeNamesTheFeedOfTheSong() async throws {
        let reads = FeedReads()
        let state = BoostShowState { guid, _ in await reads.read(guid) }
        state.keep(PlayFeed(title: "Show", websiteUrl: nil, npub: nil, feedUrl: "https://feeds.example.org/show.xml"),
                   feedGuid: "show-feed")
        let song = payload(songPayloadJSON)
        let show = BoostShow(title: "Episode show", source: .episode)
        func context() -> BoostContext {
            state.onDemandContext(action: .auto, uuid: "u", payload: song, show: show, isPrivate: false,
                                  positionSeconds: nil)
        }
        state.readFeed(of: song)
        XCTAssertNil(context().feed)
        await state.readsEnded()
        let object = try record(song, context: context())
        XCTAssertEqual(object["url"] as? String, "https://feeds.example.org/kurtisdrums.xml")
        XCTAssertNil(object["ts"])
    }

    func testEpisodeContextUsesItsOwnShow() {
        let state = BoostShowState { _, _ in nil }
        state.receive(payload(showPayloadJSON))
        let song = payload(songPayloadJSON)
        let show = BoostShow(title: "Episode show", source: .episode)
        XCTAssertEqual(state.onDemandContext(
            action: .auto, uuid: "visit", payload: song, show: show, isPrivate: false, positionSeconds: nil
        ).show, show)
        XCTAssertNil(state.onDemandContext(
            action: .boost, uuid: "manual", payload: song, show: nil, isPrivate: false, positionSeconds: nil
        ).show)
        XCTAssertEqual(state.keptShowTitle, "Homegrown Hits")
    }

    /// Item 1: the app passes `api/cases/boost/record-cases.json` of musicindex-lib at the revision f12efea.
    func testRecordCaseFileOfMusicIndexLib() throws {
        let url = try XCTUnwrap(Bundle.module.url(
            forResource: "boost-record-cases", withExtension: "json", subdirectory: "Vectors/musicindex-lib"
        ))
        let file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? Object)
        let cases = try XCTUnwrap(file["cases"] as? [Object])
        XCTAssertFalse(cases.isEmpty)
        for testCase in cases {
            let name = testCase["name"] as? String ?? "?"
            for (index, step) in (testCase["steps"] as? [Object] ?? []).enumerated() {
                let event = try XCTUnwrap(step["event"] as? Object)
                let actual = try apply(event)
                let expected = step["expected"] ?? NSNull()
                XCTAssertTrue(
                    NSDictionary(dictionary: ["v": actual]).isEqual(to: ["v": expected]),
                    "\(name) step \(index): actual \(actual), expected \(expected)"
                )
            }
        }
    }

    private func apply(_ event: Object) throws -> Any {
        func text(_ value: Any?) -> String? { value as? String }
        switch event["op"] as? String {
        case "default_app_name":
            return boostDefaultAppName()
        case "show":
            guard let show = boostShow(
                liveItemTitle: text(event["live_item_title"]), showPayloadTitle: text(event["show_payload_title"]),
                playingStationName: text(event["station_name"])
            ) else { return NSNull() }
            return ["title": show.title, "source": Self.sourceName(show.source)]
        case "payload_kind":
            let payload = try decoded(event["payload"])
            let kind = switch relayPayloadKind(payload: payload) {
            case .song: "song"
            case .show: "show"
            case .other: "other"
            }
            let kept = boostKeptShowTitle(kept: text(event["kept"]), payload: payload)
            return ["kind": kind, "kept": kept.map { $0 as Any } ?? NSNull()]
        case "record":
            let payloadObject = try XCTUnwrap(event["payload"] as? Object)
            var payload = try decoded(payloadObject)
            payload.podcastName = text(payloadObject["podcastName"])
            let partObject = try XCTUnwrap(event["part"] as? Object)
            let destinationObject = try XCTUnwrap(partObject["destination"] as? Object)
            var destination = payload.destinations[0]
            destination.name = text(destinationObject["name"])
            destination.customKey = text(destinationObject["customKey"])
            destination.customValue = text(destinationObject["customValue"])
            let part = BoostPart(destination: destination, msat: try XCTUnwrap(partObject["msat"] as? NSNumber).int64Value)
            let senderObject = try XCTUnwrap(event["sender"] as? Object)
            let sender = BoostSender(
                message: text(senderObject["message"]), senderName: text(senderObject["sender_name"]),
                appName: try XCTUnwrap(text(senderObject["app_name"])),
                appVersion: text(senderObject["app_version"])
            )
            let contextObject = try XCTUnwrap(event["context"] as? Object)
            let show = (contextObject["show"] as? Object).map { value in
                BoostShow(title: text(value["title"]) ?? "", source: Self.source(text(value["source"])))
            }
            let feed = (contextObject["feed"] as? Object).map { value in
                BoostFeed(key: text(value["key"]) ?? "", url: text(value["url"]) ?? "")
            }
            let context = BoostContext(
                action: text(contextObject["action"]) == "auto" ? .auto : .boost,
                uuid: text(contextObject["uuid"]) ?? "", show: show,
                songFeedTitle: text(contextObject["song_feed_title"]), feed: feed,
                positionSeconds: (contextObject["position_seconds"] as? NSNumber)?.doubleValue
            )
            let total = try XCTUnwrap(event["total_sats"] as? NSNumber).int64Value
            let records = boostTlvRecords(part: part, payload: payload, totalSats: total, sender: sender, context: context)
            return [
                "json": boostRecordJson(part: part, payload: payload, totalSats: total, sender: sender, context: context),
                "tlv_records": records.map { ["tlv_type": String($0.tlvType), "value": $0.value] }
            ]
        default:
            XCTFail("No step for op \(event["op"] ?? "nil")")
            return NSNull()
        }
    }

    private func decoded(_ value: Any?) throws -> RelayValuePayload {
        let object = try XCTUnwrap(value as? Object)
        return try XCTUnwrap(decodeLiveValue(body: JSONSerialization.data(withJSONObject: object)))
    }

    private static func sourceName(_ source: BoostShowSource) -> String {
        switch source {
        case .liveItem: "live_item"
        case .showPayload: "show_payload"
        case .station: "station"
        case .episode: "episode"
        }
    }

    private static func source(_ name: String?) -> BoostShowSource {
        switch name {
        case "live_item": .liveItem
        case "show_payload": .showPayload
        case "episode": .episode
        default: .station
        }
    }

    /// Item 2: a new stream removes the kept show payload.
    func testNewStreamRemovesTheKeptShowPayload() throws {
        let state = BoostShowState { _, _ in nil }
        state.receive(payload(showPayloadJSON))
        XCTAssertEqual(state.keptShowTitle, "Homegrown Hits")
        let song = payload(songPayloadJSON)
        state.receive(song)
        XCTAssertEqual(state.keptShowTitle, "Homegrown Hits", "A song payload keeps the show.")
        XCTAssertEqual(
            try record(song, context: state.context(
                action: .boost, uuid: "u", payload: song, liveItemTitle: nil, playingStationName: nil
            ))["episode"] as? String,
            "Jeff Across The Street LIVE on Homegrown Hits"
        )

        state.streamStarted()

        XCTAssertNil(state.keptShowTitle)
        XCTAssertEqual(
            try record(song, context: state.context(
                action: .boost, uuid: "u", payload: song, liveItemTitle: nil, playingStationName: nil
            ))["episode"] as? String,
            "Jeff Across The Street"
        )
    }

    /// Item 3: a live item plays while the station "home HLS" is selected. The boost names the show of the live
    /// item, not the selected station.
    func testLiveItemWithADifferentSelectedStationNamesTheLiveItem() async throws {
        let selectedStation = "home HLS"
        let stationPlays = BoostShowState.stationPlays(transportIsTrack: false, liveItemPlays: true, state: .playing)
        XCTAssertFalse(stationPlays, "A selected station does not play while a live item plays.")
        XCTAssertTrue(BoostShowState.stationPlays(transportIsTrack: false, liveItemPlays: false, state: .playing))

        let reads = FeedReads()
        let state = BoostShowState { guid, _ in await reads.read(guid) }
        let song = payload(songPayloadJSON)
        state.receive(song)
        await state.readsEnded()
        let context = state.context(
            action: .boost, uuid: "u", payload: song,
            liveItemTitle: "Homegrown Hits", playingStationName: stationPlays ? selectedStation : nil
        )
        let object = try record(song, context: context)

        XCTAssertEqual(object["episode"] as? String, "Jeff Across The Street LIVE on Homegrown Hits")
        XCTAssertEqual(object["podcast"] as? String, "Kurtisdrums")
        XCTAssertEqual(object["url"] as? String, "https://feeds.example.org/kurtisdrums.xml")
        XCTAssertNil(object["ts"])
        XCTAssertFalse(String(describing: object).contains(selectedStation))
        XCTAssertFalse(object.keys.contains { $0.hasPrefix("remote_") })
    }

    /// Item 4: a song payload with no `podcastName` starts one read of the index feed title. A later payload and a
    /// boost make no new request.
    func testSongFeedTitleIsReadOneTimeAndKept() async throws {
        let reads = FeedReads()
        let state = BoostShowState { guid, _ in await reads.read(guid) }
        let song = payload(songPayloadJSON)

        state.receive(song)
        state.receive(song)
        await state.readsEnded()
        let readsBeforeBoost = await reads.guids
        XCTAssertEqual(readsBeforeBoost, ["song-feed"])
        XCTAssertEqual(state.feedTitle(feedGuid: "song-feed"), "Kurtisdrums")

        state.receive(song)
        let object = try record(song, context: state.context(
            action: .boost, uuid: "u", payload: song, liveItemTitle: nil, playingStationName: nil
        ))
        await state.readsEnded()

        XCTAssertEqual(object["podcast"] as? String, "Kurtisdrums")
        let readsAfterBoost = await reads.guids
        XCTAssertEqual(readsAfterBoost, ["song-feed"], "A boost and a later payload make no new request.")
    }

    /// musicindex ADR 0149 R-PODSEARCH-5 item 5: the song feed title read uses the group of the payload. A payload
    /// with "group": "podcast" reads /podcast/v1, and a payload with no key reads /v1.
    func testTheSongFeedTitleReadUsesTheGroupOfThePayload() async throws {
        let body = Data(#"{"data":{"feed_guid":"song-feed","title":"Kurtisdrums"}}"#.utf8)
        let podcastJSON = songPayloadJSON.replacingOccurrences(of: #""type": "music","#,
                                                               with: #""type": "music", "group": "podcast","#)
        XCTAssertNotEqual(podcastJSON, songPayloadJSON)
        XCTAssertEqual(payload(podcastJSON).group, "podcast")
        for (json, path) in [(podcastJSON, "/podcast/v1/feeds/song-feed"), (songPayloadJSON, "/v1/feeds/song-feed")] {
            let http = FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: body)])
            let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
            let state = BoostShowState { guid, group in
                (try? await client.playFeed(guid: guid, group: group, now: 0)) ?? nil
            }
            state.receive(payload(json))
            await state.readsEnded()
            let paths = await http.requestedURLs().map(\.path)
            XCTAssertEqual(paths, [path])
            XCTAssertEqual(state.feedTitle(feedGuid: "song-feed"), "Kurtisdrums")
        }
    }

    /// musicindex ADR 0149 R-PODSEARCH-5 item 5: a dead block payload with "group": "podcast" also reads /podcast/v1.
    /// `trackSongSelect` gives no song for a dead block, so the group comes from `relayPayloadGroup`.
    func testADeadBlockPayloadWithTheGroupPodcastReadsThePodcastPath() async throws {
        let body = Data(#"{"data":{"feed_guid":"song-feed","title":"Kurtisdrums"}}"#.utf8)
        var dead = payload(songPayloadJSON.replacingOccurrences(of: #""type": "music","#,
                                                                with: #""type": "music", "group": "podcast","#))
        dead.isDeadBlock = true
        XCTAssertNil(trackSongSelect(queue: nil, title: "", payload: dead))
        XCTAssertEqual(relayPayloadGroup(payload: dead), .podcast)
        let http = FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: body)])
        let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
        let state = BoostShowState { guid, group in
            (try? await client.playFeed(guid: guid, group: group, now: 0)) ?? nil
        }
        state.receive(dead)
        await state.readsEnded()
        let paths = await http.requestedURLs().map(\.path)
        XCTAssertEqual(paths, ["/podcast/v1/feeds/song-feed"])
        XCTAssertEqual(state.feedTitle(feedGuid: "song-feed"), "Kurtisdrums")
    }
}
