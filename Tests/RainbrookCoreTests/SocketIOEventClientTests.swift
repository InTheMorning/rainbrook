import Foundation
import XCTest
@testable import RainbrookCore

final class SocketIOEventClientTests: XCTestCase {
    func testHandshakeConnectPingEventAndStop() async {
        let http = PollingFake([
            .init(status: 200, body: Data("0{\"sid\":\"s1\",\"pingInterval\":1000,\"pingTimeout\":2000}".utf8)),
            .init(status: 200, body: Data()),
            .init(status: 200, body: Data("40/event,\u{001e}2\u{001e}42/event,[\"remoteValue\",{\"title\":\"Song\"}]".utf8))
        ])
        let client = SocketIOEventClient(pollingURL: URL(string: "https://example.test/socket.io/?EIO=4&transport=polling&event_id=id")!, http: http, sleep: { _ in try await Task.sleep(for: .seconds(30)) })
        let updates = await client.start()
        await http.waitForRequests(5)
        let records = await http.requests
        XCTAssertEqual(records[1].body, "40/event,")
        XCTAssertEqual(URLComponents(url: records[0].url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "event_id" })?.value, "id")
        XCTAssertEqual(records[1].url.queryValue("sid"), "s1")
        XCTAssertEqual(records[2].body, nil)
        XCTAssertEqual(records[4].body, "3")
        var iterator = updates.makeAsyncIterator()
        var gotEvent = false
        for _ in 0..<5 {
            guard let update = await iterator.next() else { break }
            if update == .event(ServerSentEvent(event: "remoteValue", id: nil, data: #"{"title":"Song"}"#)) { gotEvent = true; break }
        }
        XCTAssertTrue(gotEvent)
        await client.stop()
        let countAtStop = await http.requests.count
        try? await Task.sleep(for: .milliseconds(10))
        let countAfterStop = await http.requests.count
        XCTAssertEqual(countAfterStop, countAtStop)
        let tail = await iterator.next()
        XCTAssertEqual(tail, .status(.stopped(.requested)))
    }

    func testFailuresUseIncreasingBackoff() async {
        let http = PollingFake([
            .init(status: 400, body: Data()), .init(status: 400, body: Data()),
            .init(status: 400, body: Data())
        ])
        let client = SocketIOEventClient(pollingURL: URL(string: "https://example.test/socket.io/?EIO=4&transport=polling&event_id=id")!, http: http, sleep: { _ in })
        var updates = await client.start().makeAsyncIterator()
        var waits: [Int] = []
        for _ in 0..<8 {
            guard let update = await updates.next() else { break }
            if case .status(.waiting(let seconds)) = update { waits.append(seconds) }
            if waits.count == 2 { break }
        }
        XCTAssertEqual(waits, [1, 2])
        await client.stop()
    }

    func testConnectedResetsBackoffToOneSecond() async {
        let http = PollingFake([
            .init(status: 400, body: Data()),
            .init(status: 200, body: Data("0{\"sid\":\"s1\",\"pingInterval\":1000,\"pingTimeout\":2000}".utf8)),
            .init(status: 200, body: Data()),
            .init(status: 200, body: Data("40/event,".utf8)),
            .init(status: 200, body: Data("1".utf8)),
            .init(status: 400, body: Data())
        ])
        let client = SocketIOEventClient(pollingURL: URL(string: "https://example.test/socket.io/?EIO=4&transport=polling&event_id=id")!, http: http, sleep: { _ in })
        var updates = await client.start().makeAsyncIterator()
        var waits: [Int] = []
        for _ in 0..<12 {
            guard let update = await updates.next() else { break }
            if case .status(.waiting(let seconds)) = update { waits.append(seconds) }
            if waits.count == 2 { break }
        }
        XCTAssertEqual(waits, [1, 1])
        await client.stop()
    }

    // ADR 0032 rule 5.4: a ping in the handshake answer, after the open packet, gets a pong.
    func testPingInHandshakeAnswerGetsPong() async {
        let http = PollingFake([
            .init(status: 200, body: Data("0{\"sid\":\"s1\",\"pingInterval\":1000,\"pingTimeout\":2000}\u{001e}2".utf8))
        ])
        let client = SocketIOEventClient(pollingURL: URL(string: "https://example.test/socket.io/?EIO=4&transport=polling&event_id=id")!, http: http, sleep: { _ in try await Task.sleep(for: .seconds(30)) })
        // Keep the stream. A dropped stream stops the client.
        let updates = await client.start()
        await http.waitForRequests(4)
        let records = await http.requests
        XCTAssertEqual(records[1].body, "40/event,")
        XCTAssertEqual(records[2].body, "3")
        XCTAssertEqual(records[2].url.queryValue("sid"), "s1")
        XCTAssertNil(records[3].body)
        await client.stop()
        for await _ in updates {}
    }

    // ADR 0032 rule 6: after a network change, the old connection gives no event, even when its poll returns.
    func testOldConnectionGivesNoEventAfterNetworkChange() async {
        let http = PollingFake([
            .init(status: 200, body: Data("0{\"sid\":\"s1\",\"pingInterval\":1000,\"pingTimeout\":2000}".utf8)),
            .init(status: 200, body: Data("42/event,[\"remoteValue\",{\"title\":\"Old\"}]".utf8), hold: true),
            .init(status: 200, body: Data("0{\"sid\":\"s2\",\"pingInterval\":1000,\"pingTimeout\":2000}".utf8)),
            .init(status: 200, body: Data("42/event,[\"remoteValue\",{\"title\":\"New\"}]".utf8))
        ])
        let client = SocketIOEventClient(pollingURL: URL(string: "https://example.test/socket.io/?EIO=4&transport=polling&event_id=id")!, http: http, sleep: { _ in try await Task.sleep(for: .seconds(30)) })
        let updates = await client.start()
        await http.waitForRequests(3)
        await client.networkChanged()
        await http.waitForRequests(7)
        await http.release()
        try? await Task.sleep(for: .milliseconds(50))
        await client.stop()
        var titles: [String] = []
        var statuses: [EventStreamStatus] = []
        for await update in updates {
            if case .event(let event) = update { titles.append(event.data) }
            if case .status(let status) = update { statuses.append(status) }
        }
        XCTAssertEqual(titles, [#"{"title":"New"}"#])
        // ADR 0038 rule 7: the network change gives a status other than live. Start gives the first `.connecting`.
        XCTAssertEqual(statuses.filter { $0 == .connecting }.count, 2)
    }
}

private actor PollingFake: PollingHTTP {
    struct Response {
        let status: Int; let body: Data; var hold = false
    }
    struct Request { let url: URL; let body: String? }
    private var responses: [Response]
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var held: [CheckedContinuation<Void, Never>] = []
    private(set) var requests: [Request] = []

    init(_ responses: [Response]) { self.responses = responses }

    func get(_ url: URL, timeout: TimeInterval) async throws -> (status: Int, body: Data) {
        requests.append(Request(url: url, body: nil)); changed()
        guard !responses.isEmpty else { await suspendUntilCanceled(); throw CancellationError() }
        let response = responses.removeFirst()
        // A held answer returns only after release(), also when the task is cancelled.
        if response.hold { await withCheckedContinuation { held.append($0) } }
        return (response.status, response.body)
    }

    func post(_ url: URL, body: Data, timeout: TimeInterval) async throws -> (status: Int, body: Data) {
        requests.append(Request(url: url, body: String(decoding: body, as: UTF8.self))); changed()
        return (200, Data())
    }

    func waitForRequests(_ count: Int) async {
        while requests.count < count { await withCheckedContinuation { waiters.append($0) } }
    }

    func release() { let ready = held; held.removeAll(); ready.forEach { $0.resume() } }

    private func changed() { let ready = waiters; waiters.removeAll(); ready.forEach { $0.resume() } }
    private func suspendUntilCanceled() async { try? await Task.sleep(for: .seconds(3600)) }
}

private extension URL {
    func queryValue(_ name: String) -> String? {
        URLComponents(url: self, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == name })?.value
    }
}
