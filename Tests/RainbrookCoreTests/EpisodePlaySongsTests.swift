import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

@MainActor
final class EpisodePlaySongsTests: XCTestCase {
    private let base = URL(string: "https://node.example")!
    private let route = """
    {"route_type":"node","address":"02aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
     "recipient_name":"Recipient","split":100,"fee":false}
    """

    private func makeSongs(_ http: SongHTTP, scene: SceneActivity? = nil) throws -> EpisodePlaySongs<String> {
        let value = try XCTUnwrap(boostReadTrackValue(bytes: Data("""
        {"data":{"feed_guid":"show","track_guid":"episode","title":"Episode","feed_title":"Show",
          "payment_routes":[\(route)],"value_time_splits":[
            {"remote_feed_guid":"album","remote_item_guid":"first","start_time":1,"duration":6,"remote_percentage":99},
            {"remote_feed_guid":"album","remote_item_guid":"second","start_time":10,"duration":3,"remote_percentage":99}
          ]}}
        """.utf8), playId: "play"))
        let client = MusicIndexClient(http: http, base: base, scene: scene ?? SceneActivity(isActive: true))
        return try XCTUnwrap(EpisodePlaySongs(client: client, value: value, playID: "play"))
    }

    /// musicindex ADR 0125 R-API-4 and R-VIEW-3 item 3: a play can start in the background.
    func testSongsOfAPlayDoNotWaitForTheOptionsWhileTheSceneIsNotActive() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http, scene: SceneActivity(isActive: false))
        songs.start {}
        try await waitUntil { await !http.calls.isEmpty }
        let calls = await http.calls
        XCTAssertFalse(calls.contains { $0.absoluteString == nodeOptionsUrl(baseUrl: base.absoluteString) },
                       "musicindex ADR 0125 R-API-4: no options request goes out in the background.")
    }

    private func batch(unknownSecond: Bool = false) -> Data {
        let second = unknownSecond ? "null" : track("second", title: "Second")
        return Data("""
        {"data":[{"feed_guid":"album","track_guid":"first","track":\(track("first", title: "First")),"superseded_by":null},
                 {"feed_guid":"album","track_guid":"second","track":\(second),"superseded_by":null}],
         "pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}
        """.utf8)
    }

    private func track(_ guid: String, title: String) -> String {
        """
        {"feed_guid":"album","track_guid":"\(guid)","title":"\(title)","feed_title":"Album",
         "release_artist":"Band","enclosure_url":"https://node.example/audio","created_at":0,"updated_at":0,
         "explicit":false,"payment_routes":[\(route)]}
        """
    }

    private func waitUntil(_ predicate: () async -> Bool) async throws {
        let clock = ContinuousClock()
        let timeout = clock.now + .seconds(5)
        while !(await predicate()) {
            guard clock.now < timeout else { throw WaitError.timeout }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    private enum WaitError: Error { case timeout }

    func testBatchReadsBeforeTargetsAndKeepsTheEpisodeBetweenSongs() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        songs.start {}
        songs.move(to: 2)
        let reading = songs.manualBoost(at: 2, language: "en")
        XCTAssertEqual(reading, .reading)
        XCTAssertFalse(TrackActions(episodeBoost: reading).isBoostActive)
        XCTAssertNil(songs.heartInputs(for: CurrentSong(split: 0, playId: "visit", playedSeconds: 0,
                                                       durationSeconds: 6)).hasValue)
        try await waitUntil { await http.batchCount == 1 }
        let calls = await http.calls
        XCTAssertEqual(calls.map(\.path), ["/v1/node/capabilities", "/v1/track-batch"])
        XCTAssertEqual(calls.last?.query, "include=payment_routes")
        let body = await http.lastBody
        let request = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: [[String: String]]])
        XCTAssertEqual(request["tracks"]?.compactMap { $0["track_guid"] }, ["first", "second"])

        await http.answer(body: batch())
        try await waitUntil { songs.manualBoost(at: 2, language: "en") != .reading }
        guard case .ready(.some(.onDemand(let title, let artist, let payload)), let show, nil) =
                songs.manualBoost(at: 2, language: "en") else { return XCTFail("Expected the song target.") }
        XCTAssertEqual(title, "First")
        XCTAssertEqual(artist, "Band")
        XCTAssertEqual(show, BoostShow(title: "Show", source: .episode))
        XCTAssertEqual(payload.episodePart?.songPercentage, 99)
        let preview = boostManualPreview(amountSats: 1_000, destinations: payload.destinations,
                                         episodePart: payload.episodePart)
        XCTAssertEqual(preview.shares.map(\.msat), [990_000, 10_000])
        XCTAssertEqual(songs.heartInputs(for: CurrentSong(split: 0, playId: "visit", playedSeconds: 1,
                                                        durationSeconds: 6)).hasValue, true)
        guard case .ready(.some(let target), nil, nil) = songs.manualBoost(at: 8, language: "en") else {
            return XCTFail("Expected the episode target.")
        }
        XCTAssertEqual(target.title, "Episode")
        guard case .onDemand(_, _, let episodePayload) = target else { return XCTFail("Expected an on-demand target.") }
        XCTAssertTrue(songs.isSong(payload))
        XCTAssertFalse(songs.isSong(episodePayload))
    }

    func testCounterVisitsCanPayAfterTheEpisodeEnds() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        songs.start {}
        try await waitUntil { await http.batchCount == 1 }

        let counter = OnDemandPlays()
        _ = counter.update(event: .start(itemId: "episode", playId: "play", durationSeconds: 15, position: 0))
        _ = counter.update(event: .songs(itemId: "episode", ranges: songs.ranges))
        var results: [OnDemandResult] = []
        for second in 1...13 { results += counter.update(event: .played(position: Double(second))) }
        results += counter.update(event: .leave(ended: true))
        XCTAssertEqual(results.count, 3)
        guard case .left = results.last else { return XCTFail("Expected the episode end after both song visits.") }
        for result in results {
            if case .songLeft(let split, let moment) = result {
                songs.songLeft(split: split, moment: moment, context: "visit \(split)")
            }
        }
        songs.end()
        XCTAssertFalse(songs.canRemove)
        XCTAssertTrue(songs.takePayments().isEmpty)
        await http.answer(body: batch())
        try await waitUntil { songs.manualBoost(at: 2, language: "en") != .reading }

        let payments = songs.takePayments()
        XCTAssertEqual(payments.map(\.payload.title), ["First", "Second"])
        XCTAssertEqual(payments.map(\.context), ["visit 0", "visit 1"])
        XCTAssertEqual(payments.map(\.payload.blockGuid), payments.map { "play:\($0.moment.playId)" })
        XCTAssertEqual(Set(payments.map(\.payload.blockGuid)).count, 2)
        XCTAssertEqual(payments.first?.artist, "Band")
        XCTAssertTrue(songs.canRemove)
    }

    /// Starts the read and answers it. The second song is unknown when `unknownSecond` is true.
    private func readSongs(_ songs: EpisodePlaySongs<String>, _ http: SongHTTP, unknownSecond: Bool = false) async throws {
        songs.start {}
        try await waitUntil { await http.batchCount == 1 }
        await http.answer(body: batch(unknownSecond: unknownSecond))
        try await waitUntil { songs.shownSong(at: 2) != nil }
    }

    func testShownSongIsTheKnownSongInItsPayableRange() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        XCTAssertNil(songs.shownSong(at: 2))
        songs.start {}
        try await waitUntil { await http.batchCount == 1 }
        XCTAssertNil(songs.shownSong(at: 2), "Before the read ends, there is no song.")
        await http.answer(body: batch(unknownSecond: true))
        try await waitUntil { songs.shownSong(at: 2) != nil }

        XCTAssertEqual(songs.shownSong(at: 2), EpisodeSongDisplay(title: "First", artist: "Band", imageUrl: nil))
        XCTAssertNil(songs.shownSong(at: 0))
        XCTAssertNil(songs.shownSong(at: 8), "Between the ranges, there is no song.")
        XCTAssertNil(songs.shownSong(at: 11), "An unknown song does not show.")
    }

    func testPreviousGoesToTheStartOfTheSongOrOfTheSongBefore() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        try await readSongs(songs, http)

        XCTAssertEqual(songs.previousPosition(from: 14), 10)
        XCTAssertEqual(songs.previousPosition(from: 13), 1, "At 3 s after the start, go to the song before.")
        XCTAssertEqual(songs.previousPosition(from: 10.5), 1)
        XCTAssertEqual(songs.previousPosition(from: 8), 1)
        XCTAssertEqual(songs.previousPosition(from: 4.5), 1)
        XCTAssertEqual(songs.previousPosition(from: 3), 0, "In the first song, go to the start of the episode.")
        XCTAssertEqual(songs.previousPosition(from: 0.5), 0)
    }

    func testNextGoesToTheStartOfTheNextSong() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        try await readSongs(songs, http)

        XCTAssertEqual(songs.nextPosition(from: 0, duration: 15), 1)
        XCTAssertEqual(songs.nextPosition(from: 2, duration: nil), 10)
        XCTAssertEqual(songs.nextPosition(from: 8, duration: 15), 10)
        XCTAssertNil(songs.nextPosition(from: 10, duration: 15))
        XCTAssertNil(songs.nextPosition(from: 14, duration: nil))
        XCTAssertNil(songs.nextPosition(from: 2, duration: 10), "The crate gets the duration.")
    }

    func testPreviousAndNextDoNotWaitForTheReadOfTheSongs() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        func positions() -> [Double?] {
            [0, 2, 8, 11, 14].flatMap { [songs.previousPosition(from: $0), songs.nextPosition(from: $0, duration: 15)] }
        }
        let before = positions()
        XCTAssertEqual(before, [0, 1, 0, 10, 1, 10, 1, nil, 10, nil])
        try await readSongs(songs, http)
        XCTAssertEqual(positions(), before)
    }

    func testRowsGiveEachSongBeforeAndAfterTheRead() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        XCTAssertEqual(songs.rows(language: "en").map(\.start), [1, 10])
        XCTAssertEqual(songs.rows(language: "en").map(\.title), [nil, nil])

        try await readSongs(songs, http, unknownSecond: true)

        XCTAssertEqual(songs.rows(language: "en").map(\.title), ["First", "Unknown song"])
        XCTAssertEqual(songs.rows(language: "en").map(\.state), [.known, .unknown])
    }

    func testTheSongListHasTheAnswersOfTheCrate() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        var list = EpisodeSongList()
        list.update(from: songs, position: 0, duration: nil, language: "en")
        XCTAssertEqual(list.rows.map(\.title), [nil, nil])
        XCTAssertNil(list.currentIndex)
        XCTAssertEqual(list.buttonText, "Songs")
        XCTAssertEqual(list.marks, [])

        try await readSongs(songs, http, unknownSecond: true)
        list.update(from: songs, position: 10, duration: 20, language: "fr")

        XCTAssertEqual(list.rows.map(\.title), ["First", "Morceau inconnu"])
        XCTAssertEqual(list.rows.map(\.isTitleMuted), [false, true])
        XCTAssertEqual(list.rows.map(\.artist), ["Band", nil])
        XCTAssertEqual(list.currentIndex, 1)
        XCTAssertEqual(list.buttonText, "Morceau 2 sur 2")
        XCTAssertEqual(list.marks, [0.05, 0.5])
    }

    func testFailedSheetReadRetriesAndUnknownSongPaysTheEpisodeManually() async throws {
        let http = SongHTTP()
        let songs = try makeSongs(http)
        songs.start {}
        songs.move(to: 2)
        try await waitUntil { await http.batchCount == 1 }
        await http.answer(status: 500)
        try await waitUntil { songs.manualBoost(at: 2, language: "en") == .failed }
        XCTAssertTrue(TrackActions(episodeBoost: .failed).isBoostActive)
        XCTAssertNil(KeptManualTarget(episode: .failed).target)

        let moment = PlayMoment(playId: "failed", itemId: "episode", playedSeconds: 6, durationSeconds: 6)
        songs.songLeft(split: 0, moment: moment, context: "failed")
        XCTAssertTrue(songs.takePayments().isEmpty)
        let sheetPosition = songs.position
        songs.sheetOpened(at: sheetPosition)
        songs.move(to: 11)
        XCTAssertEqual(songs.manualBoost(at: sheetPosition, language: "en"), .reading)
        try await waitUntil { await http.batchCount == 2 }
        await http.answer(body: batch(unknownSecond: true))
        try await waitUntil { songs.manualBoost(at: 2, language: "en") != .reading }
        guard case .ready(.some(let target), .some, nil) = songs.manualBoost(at: sheetPosition, language: "en"),
              case .ready(.some(let fallback), nil, .some(let note)) = songs.manualBoost(at: songs.position, language: "en")
        else { return XCTFail("Expected a song target and an episode target.") }
        XCTAssertEqual(target.title, "First")
        XCTAssertEqual(fallback.title, "Episode")
        XCTAssertFalse(note.isEmpty)

        songs.songLeft(split: 1, moment: moment, context: "unknown")
        songs.end()
        XCTAssertTrue(songs.takePayments().isEmpty)
        XCTAssertTrue(songs.canRemove)
    }
}

private actor SongHTTP: MusicIndexHTTP {
    typealias Answer = (status: Int, retryAfter: String?, body: Data)
    private(set) var calls: [URL] = []
    private(set) var lastBody = ""
    private(set) var batchCount = 0
    private var pending: CheckedContinuation<Answer, Never>?

    func get(_ url: URL) async throws -> Answer {
        calls.append(url)
        return (200, nil, Data(#"{"capabilities":["track_batch"]}"#.utf8))
    }

    func post(_ url: URL, json: String) async throws -> Answer {
        calls.append(url)
        batchCount += 1
        lastBody = json
        return await withCheckedContinuation { pending = $0 }
    }

    func answer(status: Int = 200, body: Data = Data()) {
        pending?.resume(returning: (status, nil, body))
        pending = nil
    }
}
