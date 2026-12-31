import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

private actor BatchHTTP: MusicIndexHTTP {
    struct Call: Sendable {
        let id: UUID
        let url: URL
        let body: String?
    }
    typealias Answer = (status: Int, retryAfter: String?, body: Data)
    nonisolated let calls: AsyncStream<Call>
    private let continuation: AsyncStream<Call>.Continuation
    private var pending: [UUID: CheckedContinuation<Answer, Error>] = [:]
    private var recorded: [Call] = []

    init() { (calls, continuation) = AsyncStream.makeStream() }

    func get(_ url: URL) async throws -> Answer { try await request(url, body: nil) }
    func post(_ url: URL, json: String) async throws -> Answer { try await request(url, body: json) }
    private func request(_ url: URL, body: String?) async throws -> Answer {
        let call = Call(id: UUID(), url: url, body: body)
        return try await withCheckedThrowingContinuation {
            pending[call.id] = $0
            recorded.append(call)
            continuation.yield(call)
        }
    }
    func answer(_ call: Call, status: Int = 200, retryAfter: String? = nil, body: Data = Data()) {
        pending.removeValue(forKey: call.id)!.resume(returning: (status, retryAfter, body))
    }
    func fail(_ call: Call) { pending.removeValue(forKey: call.id)!.resume(throwing: URLError(.networkConnectionLost)) }
    func history() -> [Call] { recorded }
}

private final class ProbeList: CrateList, @unchecked Sendable {
    enum Event: Equatable, Sendable { case open, networkFailed, closed, other }
    private let lock = NSLock()
    private var received: [Event] = []

    func events() -> [Event] { lock.withLock { received } }
    func update(event: Event) -> [ListEffect] {
        lock.withLock { received.append(event) }
        return event == .open ? [.send(request: 1, url: "https://node.example/probe", body: nil)] : []
    }
    func view(language: String) {}
    static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                         unixSecs: Int64) -> Event { .other }
    static func networkFailed(request: UInt64) -> Event { .networkFailed }
    static func clock(nowMs: UInt64, unixSecs: Int64) -> Event { .other }
    static func filter(_ filter: ListFilter) -> Event? { nil }
    static var closed: Event { .closed }
    static func isClosed(_ event: Event) -> Bool { event == .closed }
}

private final class BatchClock: @unchecked Sendable {
    private let lock = NSLock()
    private var value: UInt64 = 1_000
    func read() -> UInt64 { lock.withLock { value } }
    func set(_ value: UInt64) { lock.withLock { self.value = value } }
}

private actor BatchSleep {
    nonisolated let durations: AsyncStream<Duration>
    private let continuation: AsyncStream<Duration>.Continuation
    private var pending: CheckedContinuation<Void, Never>?
    init() { (durations, continuation) = AsyncStream.makeStream() }
    func sleep(_ duration: Duration) async {
        await withCheckedContinuation {
            pending = $0
            continuation.yield(duration)
        }
    }
    func wake() { pending?.resume(); pending = nil }
}

final class BatchTrackReadTests: XCTestCase {
    private let base = URL(string: "https://node.example")!
    private func options(_ batch: Bool) -> NodeOptions {
        nodeOptions(status: 200, body: Data("{\"capabilities\":\(batch ? "[\"track_batch\"]" : "[]")}".utf8))
    }
    private func document(_ data: Any) throws -> Data {
        try JSONSerialization.data(withJSONObject: ["data": data, "pagination": ["has_more": false],
                                                    "meta": ["api_version": "v1", "node_pubkey": "test"]])
    }
    private func track(_ index: Int) -> [String: Any] {
        ["feed_guid": "f", "track_guid": "t\(index)", "title": "Track \(index)", "feed_title": "Release",
         "enclosure_url": "https://example.org/\(index).mp3", "created_at": 0, "updated_at": 0, "explicit": false]
    }
    private func feed(_ count: Int, kind: FeedPageKind = .release) throws -> Data {
        var value: [String: Any] = ["feed_guid": "f", "title": "Release", "feed_url": "https://example.org/rss",
                                    "copy_count": 0, "created_at": 0, "updated_at": 0, "explicit": false]
        if kind == .release {
            value["tracks"] = (0..<count).map { ["track_guid": "t\($0)", "title": "Track \($0)"] }
        } else {
            value["remote_items"] = (0..<count).map {
                ["position": $0, "source": "remote_item", "remote_feed_guid": "f", "remote_track_guid": "t\($0)"] as [String: Any]
            }
        }
        return try document(value)
    }
    private func group(_ range: Range<Int>) throws -> Data {
        try document(range.map { ["feed_guid": "f", "track_guid": "t\($0)", "track": track($0), "superseded_by": NSNull()] as [String: Any] })
    }

    func testJSONRequestAndBatchCapability() async throws {
        for kind in [FeedPageKind.release, .publicPlaylist] {
            for batch in [true, false] {
                let http = BatchHTTP()
                var calls = http.calls.makeAsyncIterator()
                let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
                var views = await runner.views.makeAsyncIterator()
                await runner.send(.nodeOptions(options: options(batch)))
                await runner.openPage(kind: kind, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
                let first = await calls.next()!
                XCTAssertNil(first.body)
                await http.answer(first, body: try feed(2, kind: kind))
                if batch {
                    let post = await calls.next()!
                    XCTAssertEqual(post.url.path, "/v1/track-batch")
                    let json = try XCTUnwrap(post.body)
                    let pairs = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: [[String: String]]])
                    XCTAssertEqual(pairs["tracks"], [["feed_guid": "f", "track_guid": "t0"], ["feed_guid": "f", "track_guid": "t1"]])
                    let request = musicIndexPOSTRequest(post.url, json: json)
                    XCTAssertEqual(request.httpMethod, "POST")
                    for limit in [request.timeoutInterval, musicIndexGETRequest(post.url).timeoutInterval] {
                        XCTAssertEqual(limit, 15, "musicindex ADR 0125 R-API-4 item 3: an index request has a timeout of 15 s.")
                    }
                    XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
                    XCTAssertEqual(request.httpBody, Data(json.utf8))
                    await http.answer(post, body: try group(0..<2))
                } else {
                    for index in 0..<2 {
                        let get = await calls.next()!
                        XCTAssertNil(get.body)
                        XCTAssertEqual(get.url.path, "/v1/feeds/f/tracks/t\(index)")
                        await http.answer(get, body: try document(track(index)))
                    }
                }
                while let view = await views.next() {
                    if view.header != nil && view.state == .idle && !view.rows.contains(where: \.pending) {
                        XCTAssertEqual(view.items.count, 2)
                        break
                    }
                }
                await runner.send(.closed)
                let history = await http.history()
                XCTAssertEqual(history.count, batch ? 2 : 3)
            }
        }
    }

    func testPOST429WaitsAndRepeatsBody() async throws {
        let http = BatchHTTP()
        let clock = BatchClock()
        let timer = BatchSleep()
        var calls = http.calls.makeAsyncIterator()
        var waits = timer.durations.makeAsyncIterator()
        let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http,
                                clock: { clock.read() }, sleep: { await timer.sleep($0) })
        await runner.send(.nodeOptions(options: options(true)))
        await runner.openPage(kind: .release, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
        await http.answer(await calls.next()!, body: try feed(2))
        let post = await calls.next()!
        await http.answer(post, status: 429, retryAfter: "7")
        let duration = await waits.next()
        XCTAssertEqual(duration, .seconds(7))
        clock.set(8_000)
        await timer.wake()
        let retry = await calls.next()!
        XCTAssertEqual(retry.url, post.url)
        XCTAssertEqual(retry.body, post.body)
        await runner.send(.closed)
        await http.answer(retry, body: try group(0..<2))
    }

    func testFailedGroupKeepsRowsAndRefreshRetriesOnlyGroup() async throws {
        for kind in [FeedPageKind.release, .publicPlaylist] {
            let http = BatchHTTP()
            var calls = http.calls.makeAsyncIterator()
            let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
            var views = await runner.views.makeAsyncIterator()
            await runner.send(.nodeOptions(options: options(true)))
            await runner.openPage(kind: kind, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
            await http.answer(await calls.next()!, body: try feed(102, kind: kind))
            await http.answer(await calls.next()!, body: try group(0..<100))
            let second = await calls.next()!
            await http.fail(second)
            // musicindex ADR 0125 R-API-4: the crate sends a read again one time after a transport error.
            let repeated = await calls.next()!
            XCTAssertEqual(repeated.body, second.body)
            await http.fail(repeated)
            while let view = await views.next() {
                guard case .failed = view.state else { continue }
                XCTAssertEqual(view.items.count, 100)
                XCTAssertEqual(view.rows.count, 102)
                XCTAssertTrue(view.rows.suffix(2).allSatisfy(\.pending))
                XCTAssertTrue(view.rows.allSatisfy { !$0.showsLoading(state: view.state) })
                XCTAssertNotNil(view.state.failureText, "ADR 0058 item 129: a failed page must show the error row with Try Again.")
                let events = ListRunner<FeedPage>.refreshEvents(state: view.state, kind: kind, feedGuid: "f", group: .music)
                XCTAssertEqual(events.count, 1)
                guard case .open = events[0] else { return XCTFail("Expected open") }
                await runner.openPage(kind: kind, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
                break
            }
            let retry = await calls.next()!
            XCTAssertEqual(retry.url.path, "/v1/track-batch")
            XCTAssertEqual(retry.body, second.body)
            await http.answer(retry, body: try group(100..<102))
            while let view = await views.next() {
                if view.state == .idle && view.items.count == 102 { break }
            }
            await runner.send(.closed)
            let history = await http.history()
            XCTAssertEqual(history.filter { $0.url.path == "/v1/feeds/f" }.count, 1)
        }
        for state in [ListState.idle, .loading, .paused(untilMs: 100)] {
            XCTAssertNil(state.failureText)
            let events = ListRunner<FeedPage>.refreshEvents(state: state, kind: .release, feedGuid: "f", group: .music)
            XCTAssertEqual(events.count, 2)
            guard case .closed = events[0], case .open = events[1] else { return XCTFail("Expected closed and open") }
        }
    }

    func testPagesOpenWhileOptionsArePendingAndShareSuccessfulRead() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let client = MusicIndexClient(http: http, base: base, scene: await SceneActivity(isActive: true))
        let first = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        let second = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        await first.openPage(kind: .release, feedGuid: "a", group: .music, explicitItems: .showAll, client: client)
        await second.openPage(kind: .release, feedGuid: "b", group: .music, explicitItems: .showAll, client: client)
        var initial: [BatchHTTP.Call] = []
        for _ in 0..<3 { initial.append(await calls.next()!) }
        let optionsCall = try XCTUnwrap(initial.first { $0.url.absoluteString == nodeOptionsUrl(baseUrl: base.absoluteString) })
        XCTAssertEqual(Set(initial.filter { $0.id != optionsCall.id }.map(\.url.path)), ["/v1/feeds/a", "/v1/feeds/b"])
        await first.send(.closed)
        await http.answer(optionsCall, body: Data(#"{"capabilities":["track_batch"]}"#.utf8))
        let options = await client.openNodeOptions()?.options
        XCTAssertEqual(options?.trackBatch, true)
        let third = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
        await third.openPage(kind: .release, feedGuid: "c", group: .music, explicitItems: .showAll, client: client)
        let thirdCall = await calls.next()!
        XCTAssertEqual(thirdCall.url.path, "/v1/feeds/c")
        await second.send(.closed)
        await third.send(.closed)
        for call in initial where call.id != optionsCall.id { await http.answer(call, status: 500) }
        await http.answer(thirdCall, status: 500)
        _ = await client.openNodeOptions()
        let history = await http.history()
        XCTAssertEqual(history.filter { $0.url == optionsCall.url }.count, 1)
    }

    private static let ruleMessage = "musicindex ADR 0125 R-API-4: the crate owns the rules of the options read."

    private func activeClient(_ http: any MusicIndexHTTP, savedFilter: SavedCatalogFilter? = nil) async -> MusicIndexClient {
        MusicIndexClient(http: http, base: base, savedFilter: savedFilter, scene: await SceneActivity(isActive: true))
    }

    private func failure(_ view: NodeOptionsView?) -> ReadFailure? {
        if case .failed(_, let failure) = view?.state { failure } else { nil }
    }

    /// Lets the tasks run that could send a request. A test of "no request" needs this time.
    private func settle() async throws { try await Task.sleep(for: .milliseconds(50)) }

    private let batchOptions = Data(#"{"capabilities":["track_batch"]}"#.utf8)

    func testATransportErrorRepeatsTheOptionsReadOneTime() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let client = await activeClient(http)
        let read = Task { await client.openNodeOptions() }
        await http.fail(await calls.next()!)
        await http.fail(await calls.next()!)
        let view = await read.value
        XCTAssertEqual(failure(view), .transport, Self.ruleMessage)
        try await settle()
        let history = await http.history()
        XCTAssertEqual(history.count, 2, Self.ruleMessage)
    }

    func testAnErrorStatusDoesNotRepeatTheOptionsRead() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let client = await activeClient(http)
        let read = Task { await client.openNodeOptions() }
        await http.answer(await calls.next()!, status: 500)
        let view = await read.value
        XCTAssertEqual(failure(view), .answer, Self.ruleMessage)
        try await settle()
        let history = await http.history()
        XCTAssertEqual(history.count, 1, Self.ruleMessage)
    }

    /// ADR 0050 item 17: the node can get or lose a capability while the app runs.
    func testAReloadReadsOptionsAgainAndKeepsThemAfterAFailure() async throws {
        let with = Data(#"{"capabilities":["recent_tracks"]}"#.utf8)
        let without = Data(#"{"capabilities":[]}"#.utf8)
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let client = await activeClient(http)
        var views = await client.nodeOptionsViews().makeAsyncIterator()
        let open = Task { await client.openNodeOptions() }
        await http.answer(await calls.next()!, body: without)
        _ = await open.value
        while let view = await views.next(), view.state != .known || view.isReading {}
        let unreadable = Data("<html>".utf8)
        for (body, status, expected) in [(with, 200, true), (without, 500, true), (unreadable, 200, true),
                                         (without, 200, false)] {
            await client.reloadNodeOptions()
            await http.answer(await calls.next()!, status: status, body: body)
            while let view = await views.next(), !view.isReading {}
            var last: NodeOptionsView?
            while let view = await views.next() {
                last = view
                if !view.isReading { break }
            }
            XCTAssertEqual(last?.state, .known, Self.ruleMessage)
            XCTAssertEqual(last?.options?.recentTracks, expected, Self.ruleMessage)
            let known = await client.knownNodeOptions()
            XCTAssertEqual(known, last?.options, Self.ruleMessage)
        }
        let history = await http.history()
        XCTAssertEqual(history.count, 5)
    }

    func testTwoCallersShareOneReadAndACanceledCallerDoesNotStopIt() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let client = await activeClient(http)
        let canceled = Task { await client.openNodeOptions() }
        let call = await calls.next()!
        let second = Task { await client.openNodeOptions() }
        try await settle()
        canceled.cancel()
        let none = await canceled.value
        XCTAssertNil(none, Self.ruleMessage)
        await http.answer(call, body: batchOptions)
        let view = await second.value
        XCTAssertEqual(view?.options?.trackBatch, true, Self.ruleMessage)
        let history = await http.history()
        XCTAssertEqual(history.count, 1, Self.ruleMessage)
    }

    func testALateAnswerOfTheOldNodeChangesNothing() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let filter = await SavedCatalogFilter(defaults: UserDefaults(suiteName: "node-change-\(UUID())")!)
        let client = await activeClient(http, savedFilter: filter)
        let body = Data(#"{"capabilities":["track_batch"],"list_filters":{"feeds/recent":{"feed":["not_host"]}}}"#.utf8)
        let open = Task { await client.openNodeOptions() }
        await http.answer(await calls.next()!, body: body)
        let old = await open.value
        let defaults = MusicIndexClient.defaultNodeOptions.filterFields
        var fields = await filter.fields
        XCTAssertEqual(fields, old?.options?.filterFields)
        XCTAssertNotEqual(fields, defaults)

        await client.reloadNodeOptions()
        let late = await calls.next()!
        await client.setBase(URL(string: "https://other.example")!)
        fields = await filter.fields
        XCTAssertEqual(fields, defaults, Self.ruleMessage)
        await http.answer(late, body: body)
        try await settle()
        fields = await filter.fields
        XCTAssertEqual(fields, defaults, Self.ruleMessage)
        let known = await client.knownNodeOptions()
        XCTAssertNil(known, Self.ruleMessage)
    }

    /// A page that stays open at a node change follows the options of the new node.
    func testTheViewsEndAtANodeChangeAndTheNextViewsFollowTheNewNode() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let client = await activeClient(http)
        let views = await client.nodeOptionsViews()
        let open = Task { await client.openNodeOptions() }
        await http.answer(await calls.next()!, status: 500)
        _ = await open.value
        await client.setBase(URL(string: "https://other.example")!)
        for await _ in views {}

        var next = await client.nodeOptionsViews().makeAsyncIterator()
        let again = Task { await client.openNodeOptions() }
        let call = await calls.next()!
        XCTAssertEqual(call.url.host, "other.example", Self.ruleMessage)
        await http.answer(call, body: batchOptions)
        var last: NodeOptionsView?
        while let view = await next.next() {
            last = view
            if view.state == .known { break }
        }
        XCTAssertEqual(last?.options?.trackBatch, true, Self.ruleMessage)
        _ = await again.value
    }

    func testAReadThatFailedInTransportGoesOutAgainAtTheResume() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let scene = await SceneActivity(isActive: true)
        let client = MusicIndexClient(http: http, base: base, scene: scene)
        var views = await client.nodeOptionsViews().makeAsyncIterator()
        let open = Task { await client.openNodeOptions() }
        await http.fail(await calls.next()!)
        await http.fail(await calls.next()!)
        let failed = await open.value
        XCTAssertEqual(failure(failed), .transport)
        await MainActor.run { scene.isActive = false }
        await MainActor.run { scene.isActive = true }
        await http.answer(await calls.next()!, body: batchOptions)
        var last: NodeOptionsView?
        while let view = await views.next() {
            last = view
            if view.state == .known { break }
        }
        XCTAssertEqual(last?.options?.trackBatch, true, Self.ruleMessage)
    }

    func testNoSecondReadGoesOutWhileTheSceneIsNotActive() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let scene = await SceneActivity(isActive: true)
        let client = MusicIndexClient(http: http, base: base, scene: scene)
        let open = Task { await client.openNodeOptions() }
        let first = await calls.next()!
        await MainActor.run { scene.isActive = false }
        try await settle()
        await http.fail(first)
        try await settle()
        var history = await http.history()
        XCTAssertEqual(history.count, 1, "musicindex ADR 0125 R-API-4 and R-VIEW-3 item 3: no request while paused.")
        await MainActor.run { scene.isActive = true }
        await http.answer(await calls.next()!, body: batchOptions)
        let view = await open.value
        XCTAssertEqual(view?.options?.trackBatch, true, Self.ruleMessage)
        history = await http.history()
        XCTAssertEqual(history.count, 2)
    }

    func testACanceledReadSendsNoNetworkFailure() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let list = ProbeList()
        let runner = ListRunner(list: list, http: http)
        await runner.send(.open)
        let call = await calls.next()!
        await runner.send(.closed)
        await http.fail(call)
        try await settle()
        XCTAssertEqual(list.events(), [.open, .closed], Self.ruleMessage)
    }

    func testPageAfterFailedOptionsReadsThemAgain() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let client = MusicIndexClient(http: http, base: base, scene: await SceneActivity(isActive: true))
        for guid in ["a", "b"] {
            let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
            await runner.openPage(kind: .release, feedGuid: guid, group: .music, explicitItems: .showAll, client: client)
            let pair = [await calls.next()!, await calls.next()!]
            XCTAssertEqual(pair.filter { $0.url.path == "/v1/feeds/\(guid)" }.count, 1)
            let optionsURL = nodeOptionsUrl(baseUrl: base.absoluteString)
            let read = try XCTUnwrap(pair.first { $0.url.absoluteString == optionsURL })
            await http.answer(read, status: guid == "a" ? 500 : 200,
                              body: Data(#"{"capabilities":["track_batch"]}"#.utf8))
            if guid == "a" {
                // A direct call would start a new read. Wait until the runner gets the failed read.
                while await runner.isReadingPageOptions { await Task.yield() }
            } else {
                let options = await client.openNodeOptions()?.options
                XCTAssertEqual(options?.trackBatch, true)
            }
            await runner.send(.closed)
            for call in pair where call.id != read.id { await http.answer(call, status: 500) }
        }
        let history = await http.history()
        XCTAssertEqual(history.count, 4)
    }

    func testInformationSheetReadsTheSongsOfAnEpisodeAsAGroup() async throws {
        for known in [true, false] {
            let http = BatchHTTP()
            var calls = http.calls.makeAsyncIterator()
            let client = MusicIndexClient(http: http, base: base, scene: await SceneActivity(isActive: true))
            let capability = Data(#"{"capabilities":["track_batch"]}"#.utf8)
            if known {
                let read = Task { await client.openNodeOptions() }
                await http.answer(await calls.next()!, body: capability)
                _ = await read.value
            }
            let runner = ListRunner(list: TrackInformation(baseUrl: base.absoluteString), http: http)
            let subject = try XCTUnwrap(TrackInformationSubject(feedGuid: "show", trackGuid: "episode", group: .podcast))
            await runner.openInformation(subject, client: client)
            var first = [await calls.next()!]
            if !known {
                first.append(await calls.next()!)
                let index = try XCTUnwrap(first.firstIndex { $0.url.absoluteString == nodeOptionsUrl(baseUrl: base.absoluteString) })
                await http.answer(first.remove(at: index), body: capability)
                // The runner gets the options after the client ends its read.
                while await runner.isReadingPageOptions { await Task.yield() }
            }
            var episode = track(0)
            episode["value_time_splits"] = (0..<2).map {
                ["start_time": $0 + 1, "start_time_secs": $0 + 1, "remote_feed_guid": "f", "remote_item_guid": "t\($0)",
                 "split": 100] as [String: Any]
            }
            episode["feed_guid"] = "show"
            episode["track_guid"] = "episode"
            XCTAssertEqual(first.map(\.url.path), ["/podcast/v1/feeds/show/tracks/episode"])
            await http.answer(first[0], body: try document(episode))
            var songs = await calls.next()!
            if songs.url.path == "/podcast/v1/feeds/show" {
                await http.answer(songs, status: 404)
                songs = await calls.next()!
            }
            XCTAssertEqual(songs.url.path, "/v1/track-batch")
            XCTAssertNotNil(songs.body)
            // The sheet is ready before the answer. The answer then changes the rows.
            var views = await runner.views.makeAsyncIterator()
            let ready = await views.next()!
            XCTAssertNotNil(ready.sheet)
            XCTAssertNotEqual(titles(ready), ["Track 0", "Track 1"])
            await http.answer(songs, body: try group(0..<2))
            let filled = await views.next()!
            XCTAssertEqual(titles(filled), ["Track 0", "Track 1"])
            await runner.send(.closed)
        }
    }

    private func titles(_ view: TrackInformationView) -> [String] {
        (view.sheet?.payments?.timeSplits ?? []).compactMap {
            if case .remote(let title, _, _, _, _, _, _, _) = $0.recipients { title } else { nil }
        }
    }

    func testFailedBatchStopsLibraryAdd() async throws {
        let http = BatchHTTP()
        var calls = http.calls.makeAsyncIterator()
        let client = MusicIndexClient(http: http, base: base, scene: await SceneActivity(isActive: true))
        let read = Task { await client.openNodeOptions() }
        await http.answer(await calls.next()!, body: Data(#"{"capabilities":["track_batch"]}"#.utf8))
        _ = await read.value
        let add = Task { try await client.libraryItems(for: .releaseFeed(feedGuid: "f", group: .music)) }
        await http.answer(await calls.next()!, body: try feed(102))
        await http.answer(await calls.next()!, body: try group(0..<100))
        await http.answer(await calls.next()!, status: 500)
        do {
            _ = try await add.value
            XCTFail("Expected a failed release add")
        } catch { XCTAssertEqual(error as? LibraryAddError, .UnplayableRelease) }
    }

    /// Examines one page view of a release that is not complete.
    private func expectNoReleaseAction(_ view: FeedPageView, stored: LibraryRelease, line: UInt = #line) {
        XCTAssertFalse(view.canAddRelease, line: line)
        XCTAssertNil(LibraryRelease.forActions(feedGuid: "f", page: view, library: []), line: line)
        // A release in the Library keeps its full track list for its actions.
        XCTAssertEqual(LibraryRelease.forActions(feedGuid: "f", page: view, library: [stored]), stored, line: line)
    }

    func testReleaseActionsNeedACompletePage() async throws {
        let track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "stored", title: "Stored", artist: "Artist", releaseTitle: "Release",
                                 typeWord: "Album", audioURL: URL(string: "https://example.org/stored.mp3")!)
        let stored = LibraryRelease(group: .music, feedGuid: "f", title: "Stored", artist: "Artist", typeWord: "Album", tracks: [track])
        XCTAssertNil(LibraryRelease.forActions(feedGuid: "f", page: nil, library: []))
        XCTAssertEqual(LibraryRelease.forActions(feedGuid: "f", page: nil, library: [stored]), stored)

        let http = BatchHTTP()
        let clock = BatchClock()
        let timer = BatchSleep()
        var calls = http.calls.makeAsyncIterator()
        var waits = timer.durations.makeAsyncIterator()
        let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http,
                                clock: { clock.read() }, sleep: { await timer.sleep($0) })
        var views = await runner.views.makeAsyncIterator()
        /// Reads the views until one has the state, and examines each view before it.
        func next(_ matches: (FeedPageView) -> Bool) async throws -> FeedPageView {
            while let view = await views.next() {
                if matches(view) { return view }
                expectNoReleaseAction(view, stored: stored)
                // No more view comes after a failed read, so a wait would not end.
                if case .failed(let message) = view.state { throw URLError(.badServerResponse, userInfo: ["state": "\(message)"]) }
            }
            throw URLError(.cancelled)
        }
        await runner.send(.nodeOptions(options: options(true)))
        await runner.openPage(kind: .release, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
        await http.answer(await calls.next()!, body: try feed(102))
        let pending = try await next { $0.state == .loading && $0.rows.count == 102 }
        XCTAssertTrue(pending.rows.allSatisfy(\.pending))
        expectNoReleaseAction(pending, stored: stored)

        await http.answer(await calls.next()!, body: try group(0..<100))
        let loading = try await next { $0.state == .loading && $0.items.count == 100 }
        expectNoReleaseAction(loading, stored: stored)
        // The crate must refuse the page from its rows also when a caller gives the idle state.
        var idle = loading
        idle.state = .idle
        XCTAssertNil(LibraryRelease(feedGuid: "f", page: idle))
        // A loaded row of the same page gives its track.
        let item = try XCTUnwrap(loading.rows[0].item)
        XCTAssertEqual(LibraryTrack(item: item, page: idle)?.trackGuid, "t0")

        await http.answer(await calls.next()!, status: 429, retryAfter: "7")
        let paused = try await next { if case .paused = $0.state { true } else { false } }
        expectNoReleaseAction(paused, stored: stored)
        _ = await waits.next()
        clock.set(8_000)
        await timer.wake()
        await http.fail(await calls.next()!)
        await http.fail(await calls.next()!)
        let failed = try await next { if case .failed = $0.state { true } else { false } }
        expectNoReleaseAction(failed, stored: stored)

        await runner.openPage(kind: .release, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
        await http.answer(await calls.next()!, body: try group(100..<102))
        let complete = try await next { $0.state == .idle && $0.items.count == 102 }
        XCTAssertTrue(complete.canAddRelease)
        let full = try XCTUnwrap(LibraryRelease.forActions(feedGuid: "f", page: complete, library: []))
        XCTAssertEqual(full.tracks.count, 102)
        await runner.send(.closed)
    }

    /// Tells if the header can add to a playlist, add to the Library and download. The three actions use one rule.
    /// The actions that save nothing must not depend on the page.
    private func saveActionsAllowed(page: FeedPageView?, release: LibraryRelease?, line: UInt = #line) -> Bool {
        let save: Set<MoreAction> = [.addToPlaylist, .addToLibrary, .download]
        let allowed = Set(MoreAction.allCases.filter { FeedPageView.headerAllows($0, page: page, release: release) })
        XCTAssertEqual(allowed.subtracting(save), Set(MoreAction.allCases).subtracting(save), line: line)
        let saved = allowed.intersection(save)
        XCTAssertTrue(saved.isEmpty || saved == save, line: line)
        return !saved.isEmpty
    }

    func testHeaderSaveActionsNeedACompletePage() async throws {
        let track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "stored", title: "Stored", artist: "Artist", releaseTitle: "Release",
                                 typeWord: "Album", audioURL: URL(string: "https://example.org/stored.mp3")!)
        let stored = LibraryRelease(group: .music, feedGuid: "f", title: "Stored", artist: "Artist", typeWord: "Album", tracks: [track])
        XCTAssertFalse(saveActionsAllowed(page: nil, release: nil))
        for kind in [FeedPageKind.release, .publicPlaylist] {
            func canSave(_ view: FeedPageView, library: [LibraryRelease] = []) -> Bool {
                let release = kind == .release ? LibraryRelease.forActions(feedGuid: "f", page: view, library: library) : nil
                return saveActionsAllowed(page: view, release: release)
            }
            let http = BatchHTTP()
            let clock = BatchClock()
            let timer = BatchSleep()
            var calls = http.calls.makeAsyncIterator()
            var waits = timer.durations.makeAsyncIterator()
            let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http,
                                    clock: { clock.read() }, sleep: { await timer.sleep($0) })
            var views = await runner.views.makeAsyncIterator()
            func next(_ matches: (FeedPageView) -> Bool) async throws -> FeedPageView {
                while let view = await views.next() {
                    if matches(view) { return view }
                    XCTAssertFalse(canSave(view))
                    // No more view comes after a failed read, so a wait would not end.
                    if case .failed = view.state { throw URLError(.badServerResponse) }
                }
                throw URLError(.cancelled)
            }
            await runner.send(.nodeOptions(options: options(true)))
            await runner.openPage(kind: kind, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
            await http.answer(await calls.next()!, body: try feed(102, kind: kind))
            await http.answer(await calls.next()!, body: try group(0..<100))
            let loading = try await next { $0.state == .loading && $0.items.count == 100 }
            XCTAssertFalse(canSave(loading))
            var pending = loading
            pending.state = .idle
            XCTAssertFalse(canSave(pending))
            if kind == .release { XCTAssertTrue(canSave(loading, library: [stored])) }

            await http.answer(await calls.next()!, status: 429, retryAfter: "7")
            let paused = try await next { if case .paused = $0.state { true } else { false } }
            XCTAssertFalse(canSave(paused))
            _ = await waits.next()
            clock.set(8_000)
            await timer.wake()
            await http.fail(await calls.next()!)
            await http.fail(await calls.next()!)
            let failed = try await next { if case .failed = $0.state { true } else { false } }
            XCTAssertFalse(canSave(failed))

            await runner.openPage(kind: kind, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
            // The node has no track for the last row. The row ends without a track.
            let missing: [String: Any] = ["feed_guid": "f", "track_guid": "t101", "track": NSNull(), "superseded_by": NSNull()]
            let found: [String: Any] = ["feed_guid": "f", "track_guid": "t100", "track": self.track(100), "superseded_by": NSNull()]
            await http.answer(await calls.next()!, body: try document([found, missing]))
            let complete = try await next { $0.state == .idle && $0.items.count == 101 }
            XCTAssertEqual(complete.rows.count, 102)
            XCTAssertTrue(canSave(complete))
            await runner.send(.closed)
        }
    }

    func testFailedSingleTrackRequestStopsThePage() async throws {
        for kind in [FeedPageKind.release, .publicPlaylist] {
            func canSave(_ view: FeedPageView) -> Bool {
                let release = kind == .release ? LibraryRelease.forActions(feedGuid: "f", page: view, library: []) : nil
                return saveActionsAllowed(page: view, release: release)
            }
            let http = BatchHTTP()
            var calls = http.calls.makeAsyncIterator()
            let runner = ListRunner(list: FeedPage(baseUrl: base.absoluteString), http: http)
            var views = await runner.views.makeAsyncIterator()
            func next(_ matches: (FeedPageView) -> Bool) async throws -> FeedPageView {
                while let view = await views.next() {
                    if matches(view) { return view }
                    XCTAssertFalse(view.canAddRelease)
                    XCTAssertFalse(canSave(view))
                    // No more view comes after a failed read, so a wait would not end.
                    if case .failed = view.state { throw URLError(.badServerResponse) }
                    // With the old rule, the page became idle after the failed request.
                    if view.state == .idle && !view.rows.isEmpty { throw URLError(.cannotParseResponse) }
                }
                throw URLError(.cancelled)
            }
            await runner.send(.nodeOptions(options: options(false)))
            await runner.openPage(kind: kind, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
            await http.answer(await calls.next()!, body: try feed(3, kind: kind))
            await http.answer(await calls.next()!, body: try document(track(0)))
            await http.answer(await calls.next()!, status: 503)
            let failed = try await next { if case .failed = $0.state { true } else { false } }
            XCTAssertEqual(failed.rows.map(\.pending), [false, true, true])
            XCTAssertEqual(failed.items.map(\.trackGuid), ["t0"])
            XCTAssertFalse(failed.canAddRelease)
            XCTAssertFalse(canSave(failed))

            await runner.openPage(kind: kind, feedGuid: "f", group: .music, explicitItems: .showAll, client: nil)
            for index in 1..<3 { await http.answer(await calls.next()!, body: try document(track(index))) }
            let complete = try await next { $0.state == .idle && $0.items.count == 3 }
            XCTAssertEqual(complete.items.map(\.trackGuid), ["t0", "t1", "t2"])
            XCTAssertEqual(complete.canAddRelease, kind == .release)
            XCTAssertTrue(canSave(complete))
            await runner.send(.closed)
            // The second open sends the failed request again. It does not read the feed or a loaded track again.
            let history = await http.history()
            XCTAssertEqual(history.map(\.url.path), ["/v1/feeds/f"] + [0, 1, 1, 2].map { "/v1/feeds/f/tracks/t\($0)" })
        }
    }
}
