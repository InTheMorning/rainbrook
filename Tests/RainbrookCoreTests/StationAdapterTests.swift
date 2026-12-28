import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class StationAdapterTests: XCTestCase, @unchecked Sendable {
    private let base = URL(string: "https://node.example")!

    func testStorageKeepsDataAndSelectionAndOlderTypedFormat() throws {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let store = StationStore(defaults: defaults)
        let model = store.read(baseURL: base)
        let io = StationIO(model: model, store: store)
        _ = io.update(event: .addTyped(id: "a", name: "Station", stream: "https://stream.example/live",
                                     alternateStream: "https://stream.example/alt", trackInfo: ""))
        _ = io.update(event: .select(id: "a"))
        let bytes = try XCTUnwrap(defaults.data(forKey: "rainbrook.stations"))
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [[String: Any]])
        XCTAssertEqual(rows.first?["stream"] as? String, "https://stream.example/live")
        XCTAssertEqual(rows.first?["alternateStream"] as? String, "https://stream.example/alt")
        XCTAssertEqual(defaults.string(forKey: "rainbrook.selectedStationID"), "a")
        XCTAssertEqual(store.read(baseURL: base).view(language: "en"), model.view(language: "en"))
        let removed = try XCTUnwrap(model.update(event: .delete(id: "a")).deletion)
        _ = io.update(event: .restore(deletion: removed))
        XCTAssertEqual(store.read(baseURL: base).view(language: "en").selected, "a")
    }

    func testRefusedStoredTextReportsErrorAndGivesEmptyList() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let store = StationStore(defaults: defaults)
        for bytes in [Data("not JSON".utf8), Data([0xff])] {
            defaults.set(bytes, forKey: "rainbrook.stations")
            var reported = false
            let list = store.read(baseURL: base) { _ in reported = true }
            XCTAssertTrue(reported)
            XCTAssertTrue(list.view(language: "en").rows.isEmpty)
        }
    }

    /// musicindex ADR 0140 R-STATION-2 item 2: Close, then Open with no wait between them, keeps the reads of the list.
    @MainActor
    func testACloseDoesNotEndTheReadsOfALaterOpen() async throws {
        let store = StationStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let model = store.read(baseURL: URL(string: UITestLaunchData.indexBase)!)
        _ = model.update(event: .addFeed(id: "a", feedGuid: UITestIndexHTTP.showGuid, group: .podcast,
                                         liveItemGuid: UITestIndexHTTP.showLiveItemGuid, title: "Show", imageUrl: nil))
        let runner = ListRunner(list: StationIO(model: model, store: store), http: UITestIndexHTTP(liveReminders: true))
        let commands = StationCommands(runner: runner)
        _ = commands.send(.close)
        _ = await commands.send(.open(nowMs: 0, unixSecs: 0)).value
        try await Task.sleep(for: .milliseconds(100))
        let update = await commands.send(.select(id: "a")).value
        XCTAssertEqual(update.stations.rows.first?.rowState, .liveNow)
    }

    func testStoredStreamSelectionSurvivesFailureAndReload() throws {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = StationStore(defaults: defaults)
        let io = StationIO(model: store.read(baseURL: base), store: store)
        let stream = "https://stream.example/live"
        let alternate = "https://alternate.example/live"
        _ = io.update(event: .addTyped(id: "a", name: "Station", stream: stream,
                                      alternateStream: alternate, trackInfo: ""))
        let row = try XCTUnwrap(io.view(language: "en").stations.rows.first)
        var sources = PlayerSources()
        sources.begin(item: .typedStation, candidates: row.candidates, versions: [])
        sources.started(TrackSources.start(sources.usualTrial()))
        let entry = try XCTUnwrap(sources.selection(playID: nil, language: "en")?.entries.last)
        let selection = try XCTUnwrap(sources.select(entry, playID: nil, position: 0, stationID: row.id))
        _ = io.update(event: try XCTUnwrap(selection.stationEvent))
        XCTAssertEqual(io.view(language: "en").result?.changed, true)

        let saved = defaults.data(forKey: "rainbrook.stations")
        sources.started(try XCTUnwrap(TrackSources.failed(.noAudio, in: selection.trial)))
        XCTAssertEqual(sources.selection(playID: nil, language: "en")?.currentLabel, "Stream")
        XCTAssertEqual(defaults.data(forKey: "rainbrook.stations"), saved)

        let reopened = StationStore(defaults: UserDefaults(suiteName: suite)!).read(baseURL: base)
        let play = try XCTUnwrap(reopened.update(event: .play(id: row.id, nowMs: 0, unixSecs: 0)).play)
        XCTAssertEqual(play.candidates.map(\.sources), [[alternate], [stream]])
        let reopenedRow = try XCTUnwrap(reopened.view(language: "en").rows.first)
        XCTAssertEqual(reopenedRow.candidates, play.candidates)
        XCTAssertEqual(reopenedRow.stream, stream)
        XCTAssertEqual(reopenedRow.alternateStream, alternate)
    }

    /// musicindex ADR 0140 R-STATION-3 item 5.
    func testStoredQualitySurvivesReloadAndUsualQualityRemovesIt() throws {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = StationStore(defaults: defaults)
        let io = StationIO(model: store.read(baseURL: base), store: store)
        _ = io.update(event: .addTyped(id: "a", name: "Station", stream: "https://stream.example/live.m3u8",
                                      alternateStream: "", trackInfo: ""))
        for bandwidth in [Int64(140_800), nil] {
            _ = io.update(event: .selectQuality(id: "a", bandwidth: bandwidth))
            let reopened = StationStore(defaults: UserDefaults(suiteName: suite)!).read(baseURL: base)
            let play = try XCTUnwrap(reopened.update(event: .play(id: "a", nowMs: 0, unixSecs: 0)).play)
            XCTAssertEqual(play.selectedBandwidth, bandwidth)
        }
    }

    func testUnchangedResultDoesNotRewriteStorage() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let text = Data("[ ]".utf8)
        defaults.set(text, forKey: "rainbrook.stations")
        let store = StationStore(defaults: defaults)
        let io = StationIO(model: store.read(baseURL: base), store: store)
        _ = io.update(event: .select(id: "unknown"))
        XCTAssertEqual(defaults.data(forKey: "rainbrook.stations"), text)
    }

    func testStationRunnerDeliversFeedResponseAndRetryClock() async throws {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let store = StationStore(defaults: defaults)
        let http = StationHTTP()
        let clock = StationClock()
        let runner = ListRunner(list: StationIO(model: store.read(baseURL: base), store: store), http: http,
                                clock: { clock.read() }, sleep: { _ in })
        _ = await runner.stationSend(.addFeed(id: "a", feedGuid: "feed/a", group: .podcast,
                                             liveItemGuid: "kept", title: "Station", imageUrl: nil))
        let views = await runner.views
        await runner.send(.play(id: "a", nowMs: 0, unixSecs: 0))
        let finished = try await withThrowingTaskGroup(of: StationIO.View.self) { group in
            group.addTask {
                for await view in views where view.result?.play != nil { return view }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(for: .seconds(3))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
        XCTAssertEqual(finished.result?.play?.candidates.firstSource, "https://stream.example/live")
        XCTAssertEqual(finished.stations.rows.first?.showsLiveDot, true)
        let requests = await http.urls
        XCTAssertEqual(requests, Array(repeating: "https://node.example/podcast/v1/feeds/feed%2Fa", count: 2))
        XCTAssertEqual(store.read(baseURL: base).view(language: "en").rows.first?.candidates, [])
    }

    func testStationRunnerDeliversNetworkFailure() async throws {
        let store = StationStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let runner = ListRunner(list: StationIO(model: store.read(baseURL: base), store: store),
                                http: StationHTTP(fails: true))
        _ = await runner.stationSend(.addFeed(id: "a", feedGuid: "f", group: .music,
                                             liveItemGuid: "kept", title: "Station", imageUrl: nil))
        let views = await runner.views
        await runner.send(.open(nowMs: 0, unixSecs: 0))
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                for await view in views {
                    if case .failed = view.stations.rows.first?.state { return }
                }
                throw CancellationError()
            }
            group.addTask { try await Task.sleep(for: .seconds(3)); throw URLError(.timedOut) }
            defer { group.cancelAll() }
            _ = try await group.next()
        }
    }

    /// ADR 0053, energy audit item D1, and musicindex ADR 0140 R-STATION-2: Close ends the read after 60 s.
    func testCloseEndsTheWaitForTheNextRound() async throws {
        let store = StationStore(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let (events, continuation) = AsyncStream.makeStream(of: String.self)
        let runner = ListRunner(list: StationIO(model: store.read(baseURL: base), store: store),
                                http: StationHTTP(fails: true), clock: { 0 }, sleep: { time in
            continuation.yield("wait \(time)")
            do { try await Task.sleep(for: .seconds(3)) } catch {
                continuation.yield("cancelled")
                throw error
            }
            continuation.yield("ended")
        })
        _ = await runner.stationSend(.addFeed(id: "a", feedGuid: "f", group: .music,
                                             liveItemGuid: "kept", title: "Station", imageUrl: nil))
        var iterator = events.makeAsyncIterator()
        await runner.send(.open(nowMs: 0, unixSecs: 0))
        let started = await iterator.next()
        XCTAssertEqual(started, "wait \(Duration.milliseconds(60_000))")
        _ = await runner.stationSend(.close)
        let ended = await iterator.next()
        XCTAssertEqual(ended, "cancelled")
    }
}

private actor StationHTTP: MusicIndexHTTP {
    var urls: [String] = []
    let fails: Bool
    init(fails: Bool = false) { self.fails = fails }
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        urls.append(url.absoluteString)
        if fails { throw URLError(.notConnectedToInternet) }
        if urls.count == 1 { return (429, "0", Data()) }
        return (200, nil, Data(#"""
        {"data":{"feed_guid":"f","title":"Station","feed_url":"https://feed.example/rss",
        "copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"tracks":[],"live_items":[{
        "live_item_guid":"kept","status":"live","title":"Show","enclosure_url":"https://stream.example/live",
        "alternate_enclosures":[],"live_values":[],"confirming_relay":true,"in_now_view":true,"in_upcoming_view":false,"link_scheme_added":false}]},
        "meta":{"api_version":"1","node_pubkey":"node"},"pagination":{"has_more":false,"cursor":null}}
        """#.utf8))
    }
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.unsupportedURL)
    }
}

private final class StationClock: @unchecked Sendable {
    private let lock = NSLock()
    private var time: UInt64 = 0
    func read() -> UInt64 {
        lock.lock()
        defer { lock.unlock() }
        time += 10_000
        return time
    }
}
