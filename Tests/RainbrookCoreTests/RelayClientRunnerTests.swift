import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class RelayClientRunnerTests: XCTestCase {
    private let body = Data(#"{"title":"one"}"#.utf8)

    private func runner(
        fetcher: FakeFetcher, opener: FakeOpener, sleeper: FakeSleeper,
        snapshotURL: String = "https://relay.example.com/display",
        streamURL: String = "https://relay.example.com/display/events"
    ) -> RelayClientRunner {
        RelayClientRunner(
            snapshotURL: snapshotURL, streamURL: streamURL, eventName: "display",
            opener: opener, fetcher: fetcher, sleep: sleeper.function
        )
    }

    func testConnectingSnapshotLiveAndStoppedFinishInOrder() async {
        let opener = FakeOpener([.stream(status: 200)])
        let client = runner(fetcher: FakeFetcher([.response(200, body)]), opener: opener, sleeper: FakeSleeper(.suspend))
        var updates = await client.start().makeAsyncIterator()
        let first = await updates.next()
        let second = await updates.next()
        let third = await updates.next()
        XCTAssertEqual(first, .status(value: .connecting))
        XCTAssertEqual(second, .snapshot(value: body))
        XCTAssertEqual(third, .status(value: .live))

        await client.stop()
        let last = await updates.next()
        let end = await updates.next()
        XCTAssertEqual(last, .status(value: .stopped(value: .requested)))
        XCTAssertNil(end)
        await opener.waitUntil { $0.closed.contains(0) }
    }

    func testTerminalResponseFinishesAndClosesTheStream() async {
        let opener = FakeOpener([.stream(status: 409)])
        let client = runner(fetcher: FakeFetcher([.response(200, body)]), opener: opener, sleeper: FakeSleeper(.suspend))
        var received: [RelayUpdate] = []
        for await update in await client.start() { received.append(update) }
        XCTAssertEqual(received, [
            .status(value: .connecting), .snapshot(value: body), .status(value: .stopped(value: .notReserved))
        ])
        await opener.waitUntil { $0.closed.contains(0) }
    }

    func testCancelCommandCancelsTheSnapshotRequest() async {
        let fetcher = FakeFetcher([.suspend, .response(404, Data())])
        let client = runner(fetcher: fetcher, opener: FakeOpener([]), sleeper: FakeSleeper(.suspend))
        var updates = await client.start().makeAsyncIterator()
        await fetcher.waitUntil { $0.callCount == 1 }
        await client.networkChanged()
        await fetcher.waitUntil { $0.canceled == 1 }
        var received: [RelayUpdate] = []
        while let update = await updates.next() { received.append(update) }
        XCTAssertEqual(received, [
            .status(value: .connecting), .status(value: .connecting), .status(value: .stopped(value: .notFound))
        ])
    }

    func testTimerUsesInjectedSleepAndCancelsTheStream() async {
        let fetcher = FakeFetcher([.response(200, body), .response(404, Data())])
        let opener = FakeOpener([.stream(status: 200)])
        let sleeper = FakeSleeper(.suspend)
        let client = runner(fetcher: fetcher, opener: opener, sleeper: sleeper)
        var updates = await client.start().makeAsyncIterator()
        for _ in 0..<3 { _ = await updates.next() }
        await sleeper.waitUntil { $0.requests.count == 1 }
        let watchdog = await sleeper.requests[0]
        XCTAssertEqual(watchdog, .seconds(35))
        await sleeper.resume(0)
        let waiting = await updates.next()
        XCTAssertEqual(waiting, .status(value: .waiting(seconds: 1)))
        await opener.waitUntil { $0.closed.contains(0) }
        await sleeper.waitUntil { $0.requests.count == 2 }
        let backoff = await sleeper.requests[1]
        XCTAssertEqual(backoff, .seconds(1))
        await sleeper.resume(1)
        var tail: [RelayUpdate] = []
        while let update = await updates.next() { tail.append(update) }
        XCTAssertEqual(tail, [.status(value: .connecting), .status(value: .stopped(value: .notFound))])
    }

    func testLinesReachTheBindingAndRestartTheTimer() async {
        let opener = FakeOpener([.stream(status: 200)])
        let sleeper = FakeSleeper(.suspend)
        let client = runner(fetcher: FakeFetcher([.response(200, body)]), opener: opener, sleeper: sleeper)
        var updates = await client.start().makeAsyncIterator()
        for _ in 0..<3 { _ = await updates.next() }
        await sleeper.waitUntil { $0.requests.count == 1 }
        await opener.send(["event: display", "id: 7", "data: payload", ""], to: 0)
        let event = await updates.next()
        XCTAssertEqual(event, .event(value: RelayServerSentEvent(event: "display", id: "7", data: "payload")))
        await sleeper.waitUntil { $0.canceled.contains(0) }
        await client.stop()
    }

    func testInvalidSnapshotURLGivesFailureWithoutARequest() async {
        let fetcher = FakeFetcher([])
        let client = runner(
            fetcher: fetcher, opener: FakeOpener([]), sleeper: FakeSleeper(.suspend), snapshotURL: "http://["
        )
        var updates = await client.start().makeAsyncIterator()
        _ = await updates.next()
        let waiting = await updates.next()
        XCTAssertEqual(waiting, .status(value: .waiting(seconds: 1)))
        let count = await fetcher.callCount
        XCTAssertEqual(count, 0)
        await client.stop()
    }

    func testInvalidStreamURLGivesFailureWithoutARequest() async {
        let opener = FakeOpener([])
        let client = runner(
            fetcher: FakeFetcher([.response(200, body)]), opener: opener,
            sleeper: FakeSleeper(.suspend), streamURL: "relative/path"
        )
        var updates = await client.start().makeAsyncIterator()
        for _ in 0..<2 { _ = await updates.next() }
        let waiting = await updates.next()
        XCTAssertEqual(waiting, .status(value: .waiting(seconds: 1)))
        let count = await opener.lastEventIDs.count
        XCTAssertEqual(count, 0)
        await client.stop()
    }

    func testConsumerCancelSendsStopAndEndsTheStream() async throws {
        let machine = try RecordingSocketClient()
        let http = RunnerPollingHTTP([])
        let client = RelayClientRunner(client: machine, http: http, sleep: FakeSleeper(.suspend).function)
        let updates = await client.start()
        let consumer = Task { for await _ in updates {} }
        await http.waitUntil { $0.requests.count == 1 }
        consumer.cancel()
        await consumer.value
        await http.waitUntil { $0.canceled == 1 }
        XCTAssertEqual(machine.inputs.last, .stop)
        var tail = updates.makeAsyncIterator()
        let end = await tail.next()
        XCTAssertNil(end)
        var second = await client.start().makeAsyncIterator()
        let secondEnd = await second.next()
        XCTAssertNil(secondEnd)
    }

    func testSocketRequestsKeepBodiesAndTimeouts() async throws {
        let http = RunnerPollingHTTP([
            (200, Data(#"0{"sid":"s1","pingInterval":1000,"pingTimeout":2000}"#.utf8)),
            (200, Data()),
            (200, Data("40/event,\u{001e}2\u{001e}42/event,[\"remoteValue\",{\"title\":\"Song\"}]".utf8)),
            (200, Data())
        ])
        let client = RelayClientRunner(client: try RecordingSocketClient(), http: http, sleep: FakeSleeper(.suspend).function)
        var updates = await client.start().makeAsyncIterator()
        let connecting = await updates.next()
        let live = await updates.next()
        let event = await updates.next()
        XCTAssertEqual(connecting, .status(value: .connecting))
        XCTAssertEqual(live, .status(value: .live))
        XCTAssertEqual(event, .event(value: RelayServerSentEvent(event: "remoteValue", id: nil, data: #"{"title":"Song"}"#)))
        await http.waitUntil { $0.requests.count == 5 }
        let requests = await http.requests
        XCTAssertEqual(requests.map(\.timeout), [30, 15, 8, 15, 8])
        XCTAssertEqual(requests.map(\.body), [nil, Data("40/event,".utf8), nil, Data("3".utf8), nil])
        let query = URLComponents(url: requests[2].url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(query?.first { $0.name == "sid" }?.value, "s1")
        await client.stop()
        let stopped = await updates.next()
        let end = await updates.next()
        XCTAssertEqual(stopped, .status(value: .stopped(value: .requested)))
        XCTAssertNil(end)
        await http.waitUntil { $0.canceled == 1 }
    }
}

/// Records binding inputs for the consumer cancellation test.
private final class RecordingSocketClient: RelaySocketIoEventClientProtocol, @unchecked Sendable {
    private let lock = NSLock()
    private var recorded: [RelaySocketIoInput] = []
    private let machine: RelaySocketIoEventClient

    init() throws {
        machine = try RelaySocketIoEventClient(config: RelaySocketIoConfig(
            pollingUrl: "https://relay.example.com/socket.io/?EIO=4&transport=polling&event_id=abc",
            namespace: "/event", eventName: "remoteValue"
        ))
    }

    var inputs: [RelaySocketIoInput] { lock.withLock { recorded } }

    func handle(input: RelaySocketIoInput) -> [RelaySocketIoCommand] {
        lock.withLock {
            recorded.append(input)
            return machine.handle(input: input)
        }
    }
}

private actor RunnerPollingHTTP: PollingHTTP {
    struct Request {
        let url: URL
        let body: Data?
        let timeout: TimeInterval
    }

    private var responses: [(Int, Data)]
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private(set) var requests: [Request] = []
    private(set) var canceled = 0

    init(_ responses: [(Int, Data)]) { self.responses = responses }

    func get(_ url: URL, timeout: TimeInterval) async throws -> (status: Int, body: Data) {
        try await request(url, body: nil, timeout: timeout)
    }

    func post(_ url: URL, body: Data, timeout: TimeInterval) async throws -> (status: Int, body: Data) {
        try await request(url, body: body, timeout: timeout)
    }

    private func request(_ url: URL, body: Data?, timeout: TimeInterval) async throws -> (status: Int, body: Data) {
        requests.append(Request(url: url, body: body, timeout: timeout))
        changed()
        if !responses.isEmpty { return responses.removeFirst() }
        await suspendUntilCanceled()
        canceled += 1
        changed()
        throw CancellationError()
    }

    func waitUntil(_ condition: @Sendable (isolated RunnerPollingHTTP) -> Bool) async {
        while !condition(self) { await withCheckedContinuation { waiters.append($0) } }
    }

    private func changed() {
        let ready = waiters
        waiters.removeAll()
        ready.forEach { $0.resume() }
    }
}

private struct FakeError: Error {}

/// Suspends until the task is canceled. It uses no clock.
private func suspendUntilCanceled() async {
    let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
    for await _ in stream {}
    withExtendedLifetime(continuation) {}
}

/// A fake snapshot source. It gives its results in sequence and counts the calls.
private actor FakeFetcher: SnapshotFetching {
    enum Result {
        case response(Int, Data)
        case failure
        case suspend
    }

    private var results: [Result]
    private let whenEmpty: Result
    private(set) var callCount = 0
    private(set) var canceled = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private(set) var urls: [URL] = []

    init(_ results: [Result], whenEmpty: Result = .suspend) {
        self.results = results
        self.whenEmpty = whenEmpty
    }

    func fetch(_ url: URL) async throws -> (status: Int, body: Data) {
        callCount += 1
        urls.append(url)
        changed()
        let result = results.isEmpty ? whenEmpty : results.removeFirst()
        switch result {
        case .response(let status, let body):
            return (status, body)
        case .failure:
            throw FakeError()
        case .suspend:
            await suspendUntilCanceled()
            canceled += 1
            changed()
            throw CancellationError()
        }
    }
    func waitUntil(_ condition: @Sendable (isolated FakeFetcher) -> Bool) async {
        while !condition(self) { await withCheckedContinuation { waiters.append($0) } }
    }

    private func changed() {
        let ready = waiters
        waiters.removeAll()
        ready.forEach { $0.resume() }
    }

}

/// A fake stream source. It gives its responses in sequence and records each
/// last event ID. The test writes the lines, and the fake records each close.
private actor FakeOpener: LineStreamOpening {
    enum Plan {
        case stream(status: Int)
        case failure
    }

    private var plans: [Plan]
    private var feeds: [AsyncThrowingStream<String, Error>.Continuation] = []
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private(set) var lastEventIDs: [String?] = []
    private(set) var closed: Set<Int> = []

    init(_ plans: [Plan]) {
        self.plans = plans
    }

    func open(_ url: URL, lastEventID: String?) async throws -> LineStreamResponse {
        lastEventIDs.append(lastEventID)
        let plan = plans.isEmpty ? .failure : plans.removeFirst()
        guard case .stream(let status) = plan else { throw FakeError() }
        let index = feeds.count
        let (lines, feed) = AsyncThrowingStream.makeStream(of: String.self)
        feed.onTermination = { _ in
            Task { await self.markClosed(index) }
        }
        feeds.append(feed)
        changed()
        return LineStreamResponse(status: status, lines: lines)
    }

    func send(_ lines: [String], to index: Int) {
        for line in lines {
            feeds[index].yield(line)
        }
    }

    func finish(_ index: Int) {
        feeds[index].finish()
    }

    func waitUntil(_ condition: @Sendable (isolated FakeOpener) -> Bool) async {
        while !condition(self) {
            await withCheckedContinuation { waiters.append($0) }
        }
    }

    private func markClosed(_ index: Int) {
        closed.insert(index)
        changed()
    }

    private func changed() {
        let ready = waiters
        waiters.removeAll()
        ready.forEach { $0.resume() }
    }
}

/// A fake sleep function. It records each requested time.
///
/// A suspended sleep ends when the test resumes it, or when its task is canceled.
private actor FakeSleeper {
    enum Mode {
        case immediate
        case suspend
        case suspendOnly(Duration)
    }

    private let mode: Mode
    private var pending: [Int: CheckedContinuation<Void, Error>] = [:]
    private var resumedEarly: Set<Int> = []
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private(set) var requests: [Duration] = []
    private(set) var canceled: Set<Int> = []

    init(_ mode: Mode) {
        self.mode = mode
    }

    nonisolated var function: @Sendable (Duration) async throws -> Void {
        { duration in try await self.sleep(duration) }
    }

    func resume(_ index: Int) {
        if let continuation = pending.removeValue(forKey: index) {
            continuation.resume()
        } else {
            resumedEarly.insert(index)
        }
    }

    func waitUntil(_ condition: @Sendable (isolated FakeSleeper) -> Bool) async {
        while !condition(self) {
            await withCheckedContinuation { waiters.append($0) }
        }
    }

    private func sleep(_ duration: Duration) async throws {
        let index = requests.count
        requests.append(duration)
        changed()
        guard shouldSuspend(duration) else {
            try Task.checkCancellation()
            return
        }
        try await withTaskCancellationHandler {
            try await self.suspend(index)
        } onCancel: {
            Task { await self.cancel(index) }
        }
    }

    private func suspend(_ index: Int) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            if canceled.contains(index) {
                continuation.resume(throwing: CancellationError())
            } else if resumedEarly.contains(index) {
                continuation.resume()
            } else {
                pending[index] = continuation
            }
        }
    }

    private func shouldSuspend(_ duration: Duration) -> Bool {
        switch mode {
        case .immediate:
            return false
        case .suspend:
            return true
        case .suspendOnly(let suspended):
            return duration == suspended
        }
    }

    private func cancel(_ index: Int) {
        canceled.insert(index)
        pending.removeValue(forKey: index)?.resume(throwing: CancellationError())
        changed()
    }

    private func changed() {
        let ready = waiters
        waiters.removeAll()
        ready.forEach { $0.resume() }
    }
}
