import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class SearchListRunnerTests: XCTestCase {
    private let options = SearchListOptions(plan: SearchPlanOptions(
        sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true
    ), playlistLinks: true)
    private let base = URL(string: "https://search.example")!

    private func fixture() throws -> Data {
        let url = Bundle.module.url(forResource: "search", withExtension: "json", subdirectory: "Vectors/musicindex")!
        return try Data(contentsOf: url)
    }

    private func runner(_ http: ControlledSearchHTTP, clock: SearchClock = SearchClock()) -> SearchListRunner {
        SearchListRunner(http: http, base: base, options: options, clock: { clock.read() }, sleep: { _ in
            throw CancellationError()
        })
    }

    private func view(
        _ runner: SearchListRunner, matching predicate: @escaping @Sendable (SearchListView) -> Bool
    ) async throws -> SearchListView {
        try await withThrowingTaskGroup(of: SearchListView.self) { group in
            group.addTask {
                for await view in await runner.views { if predicate(view) { return view } }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(for: .seconds(3))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }

    func testOpenRunsPlanRequestsAndPublishesResponseRows() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        let urls = await http.urls()
        let plan = searchPlan(text: "title", options: options.plan)
        guard case .send(let feed, let track, let publisher) = plan else { return XCTFail("Expected requests") }
        let expected = [("feed", feed), ("track", track), ("publisher", publisher)].compactMap { type, request in
            request.map { (type, $0) }
        }
        XCTAssertEqual(urls.count, expected.count)
        for (type, request) in expected {
            let url = try XCTUnwrap(urls.first { url in
                URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(URLQueryItem(name: "type", value: type)) == true
            })
            XCTAssertEqual(url.host, base.host)
            XCTAssertEqual(url.path, "/v1/search")
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
            if let q = request.q { XCTAssertTrue(items.contains(URLQueryItem(name: "q", value: q))) }
            for param in request.params { XCTAssertTrue(items.contains(URLQueryItem(name: param.name, value: param.value))) }
            if type == "publisher" { XCTAssertTrue(items.contains(URLQueryItem(name: "include", value: "link_facts"))) }
        }
        await http.answerAll(body: try fixture())
        let result = try await view(runner) { $0.scopes.allSatisfy { $0.state == .idle } }
        XCTAssertEqual(result.all.releases.first?.title, "Album Title")
        XCTAssertFalse(result.all.tracks.isEmpty)
        XCTAssertFalse(result.all.publishers.isEmpty)
        await runner.send(.closed)
    }

    func testClosedCancelsRequestsAndRejectsLateResponse() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await runner.send(.closed)
        let result = try await view(runner) { $0.scopes.allSatisfy { $0.rows.isEmpty && $0.state == .idle } }
        XCTAssertTrue(result.all.releases.isEmpty)
        await http.answerAll(body: try fixture())
        let completed = await http.waitForCompletions(3)
        XCTAssertEqual(completed, 3)
        await runner.send(.clock(nowMs: 0))
        let late = try await view(runner) { $0.scopes.allSatisfy { $0.rows.isEmpty && $0.state == .idle } }
        XCTAssertTrue(late.all.releases.isEmpty)
        XCTAssertTrue(late.all.tracks.isEmpty)
        XCTAssertTrue(late.all.publishers.isEmpty)
        let cancellations = await http.cancellations()
        XCTAssertEqual(cancellations, 3)
    }

    func testPausedOpenWaitsForResume() async throws {
        let http = ControlledSearchHTTP()
        let clock = SearchClock(40)
        let runner = runner(http, clock: clock)
        await runner.send(.appPaused)
        await runner.send(.open(text: "title"))
        _ = try await view(runner) { $0.scopes.allSatisfy { $0.state == .loading } }
        let before = await http.urls()
        XCTAssertTrue(before.isEmpty)
        await runner.send(.appResumed(nowMs: clock.read()))
        await http.waitForCalls(3)
        let after = await http.urls()
        XCTAssertEqual(after.count, 3)
        await runner.send(.closed)
        await http.answerAll(body: try fixture())
    }

    func testWakeAtSleepsUntilTimeAndSendsClock() async throws {
        let http = ControlledSearchHTTP()
        let clock = SearchClock(100)
        let timer = SearchSleep()
        let runner = SearchListRunner(http: http, base: base, options: options, clock: { clock.read() }, sleep: {
            try await timer.sleep($0)
        })
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.answerFirst(status: 429, retryAfter: "2", body: Data())
        let duration = await timer.waitForSleep()
        XCTAssertEqual(duration, .milliseconds(2_000))
        clock.set(2_100)
        await timer.wake()
        await http.waitForCalls(4)
        let result = try await view(runner) { $0.scopes.contains { $0.state == .loading } }
        XCTAssertFalse(result.scopes.isEmpty)
        let timerCalls = await timer.count()
        XCTAssertEqual(timerCalls, 1)
        await runner.send(.closed)
        await http.answerAll(body: try fixture())
    }

    func testReopenedScreenKeepsSortAndPublishesViews() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.sort(sort: .zToA))
        await runner.send(.open(text: "first"))
        await http.waitForCalls(3)
        await runner.send(.closed)
        await http.answerAll(body: try fixture())
        _ = await http.waitForCompletions(3)
        _ = try await view(runner) { $0.scopes.allSatisfy { $0.rows.isEmpty } }
        await runner.send(.open(text: "second"))
        await http.waitForCalls(6)
        await http.answerAll(body: try fixture())
        let result = try await view(runner) { $0.scopes.allSatisfy { $0.state == .idle } }
        XCTAssertEqual(result.sort, .zToA)
        XCTAssertFalse(result.all.releases.isEmpty)
        await runner.send(.closed)
    }

    func testNetworkFailurePublishesFailedState() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.failAll()
        let result = try await view(runner) { $0.scopes.allSatisfy { if case .failed = $0.state { true } else { false } } }
        for scope in result.scopes {
            guard case .failed(let text) = scope.state else { return XCTFail("Expected failed state") }
            XCTAssertFalse(text.isEmpty)
        }
        await runner.send(.closed)
    }

    func testScopeCountTextAndVoiceOverName() async throws {
        let http = ControlledSearchHTTP()
        let runner = runner(http)
        await runner.send(.open(text: "title"))
        await http.waitForCalls(3)
        await http.answerAll(body: try fixture())
        let result = try await view(runner) { $0.scopes.allSatisfy { $0.state == .idle } }
        var scope = try XCTUnwrap(result.scopes.first { $0.scope == .tracks })
        XCTAssertEqual(scope.countText, "\(scope.rows.count)+")
        XCTAssertEqual(scope.countLabel, "Tracks, \(scope.rows.count) or more results")
        scope.hasMore = false
        XCTAssertEqual(scope.countText, "\(scope.rows.count)")
        XCTAssertEqual(scope.countLabel, "Tracks, \(scope.rows.count) results")
        scope.rows = []
        XCTAssertEqual(scope.countText, "0")
        XCTAssertEqual(scope.countLabel, "Tracks, 0 results")
        scope.hasMore = true
        XCTAssertNil(scope.countText)
        XCTAssertEqual(scope.countLabel, "Tracks")
        await runner.send(.closed)
    }

    func testScopeCountLabelUsesThePluralRule() {
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 0, hasMore: false), "Tracks, 0 results")
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 1, hasMore: false), "Tracks, 1 result")
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 12, hasMore: false), "Tracks, 12 results")
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 1, hasMore: true),
                       "Tracks, 1 or more results")
        XCTAssertEqual(SearchListScopeView.countLabel(title: "Tracks", count: 20, hasMore: true),
                       "Tracks, 20 or more results")
    }
}

private final class SearchClock: @unchecked Sendable {
    private let lock = NSLock()
    private var value: UInt64
    init(_ value: UInt64 = 0) { self.value = value }
    func read() -> UInt64 { lock.withLock { value } }
    func set(_ value: UInt64) { lock.withLock { self.value = value } }
}

private actor ControlledSearchHTTP: MusicIndexHTTP {
    private typealias Answer = (status: Int, retryAfter: String?, body: Data)
    private var requests: [URL] = []
    private var pending: [CheckedContinuation<Answer, Error>] = []
    private var callWaiters: [(Int, CheckedContinuation<Void, Never>)] = []
    private var completionWaiters: [(Int, CheckedContinuation<Int, Never>)] = []
    private var completed = 0
    private var canceled = 0

    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        requests.append(url)
        let result = try await withCheckedThrowingContinuation { continuation in
            pending.append(continuation)
            let ready = callWaiters.filter { requests.count >= $0.0 }
            callWaiters.removeAll { requests.count >= $0.0 }
            for (_, waiter) in ready { waiter.resume() }
        }
        if Task.isCancelled { canceled += 1 }
        completed += 1
        let ready = completionWaiters.filter { completed >= $0.0 }
        completionWaiters.removeAll { completed >= $0.0 }
        for (_, waiter) in ready { waiter.resume(returning: completed) }
        return result
    }

    func urls() -> [URL] { requests }
    func cancellations() -> Int { canceled }
    func waitForCalls(_ count: Int) async {
        if requests.count >= count { return }
        await withCheckedContinuation { callWaiters.append((count, $0)) }
    }
    func waitForCompletions(_ count: Int) async -> Int {
        if completed >= count { return completed }
        return await withCheckedContinuation { completionWaiters.append((count, $0)) }
    }
    func answerFirst(status: Int, retryAfter: String?, body: Data) {
        pending.removeFirst().resume(returning: (status, retryAfter, body))
    }
    func answerAll(body: Data) {
        let current = pending
        pending = []
        for continuation in current { continuation.resume(returning: (200, nil, body)) }
    }
    func failAll() {
        let current = pending
        pending = []
        for continuation in current { continuation.resume(throwing: URLError(.notConnectedToInternet)) }
    }
}

private actor SearchSleep {
    private var duration: Duration?
    private var sleeper: CheckedContinuation<Void, Never>?
    private var observer: CheckedContinuation<Duration, Never>?
    private var calls = 0

    func sleep(_ duration: Duration) async throws {
        calls += 1
        self.duration = duration
        await withCheckedContinuation { continuation in
            sleeper = continuation
            observer?.resume(returning: duration)
            observer = nil
        }
    }
    func waitForSleep() async -> Duration {
        if let duration { return duration }
        return await withCheckedContinuation { observer = $0 }
    }
    func wake() { sleeper?.resume(); sleeper = nil }
    func count() -> Int { calls }
}
