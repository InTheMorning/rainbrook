import Foundation
import MusicIndexFFI

/// One HTTP response with a body of text lines.
public struct LineStreamResponse: Sendable {
    public let status: Int
    public let lines: AsyncThrowingStream<String, Error>

    public init(status: Int, lines: AsyncThrowingStream<String, Error>) {
        self.status = status
        self.lines = lines
    }
}

public protocol LineStreamOpening: Sendable {
    /// Sends GET with Accept: text/event-stream and, if not nil, Last-Event-ID.
    func open(_ url: URL, lastEventID: String?) async throws -> LineStreamResponse
}

public protocol SnapshotFetching: Sendable {
    /// Sends GET and gives the status and the body.
    func fetch(_ url: URL) async throws -> (status: Int, body: Data)
}

public protocol PollingHTTP: Sendable {
    func get(_ url: URL, timeout: TimeInterval) async throws -> (status: Int, body: Data)
    func post(_ url: URL, body: Data, timeout: TimeInterval) async throws -> (status: Int, body: Data)
}

/// Runs the binding commands on one actor. The binding owns the client state.
public actor RelayClientRunner {
    private enum Client {
        case events(any RelayEventStreamClientProtocol, any LineStreamOpening, any SnapshotFetching)
        case socket(any RelaySocketIoEventClientProtocol, any PollingHTTP)
    }

    private let client: Client
    private let sleep: @Sendable (Duration) async throws -> Void
    private var operations: [UInt64: Task<Void, Never>] = [:]
    private var continuation: AsyncStream<RelayUpdate>.Continuation?
    private var started = false
    private var stopped = false

    public init(
        snapshotURL: String, streamURL: String, eventName: String,
        replayCount: Int = 0, continueCodes: [String] = [],
        opener: any LineStreamOpening, fetcher: any SnapshotFetching,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.client = .events(RelayEventStreamClient(config: RelayEventStreamConfig(
            snapshotUrl: snapshotURL, streamUrl: streamURL, eventName: eventName,
            replayCount: UInt64(max(0, replayCount)), continueCodes: continueCodes, watchdogSeconds: 35
        )), opener, fetcher)
        self.sleep = sleep
    }

    public init(
        client: any RelaySocketIoEventClientProtocol, http: any PollingHTTP,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.client = .socket(client, http)
        self.sleep = sleep
    }

    public func start() -> AsyncStream<RelayUpdate> {
        let (stream, continuation) = AsyncStream.makeStream(of: RelayUpdate.self)
        guard !started, !stopped else {
            continuation.finish()
            return stream
        }
        started = true
        self.continuation = continuation
        continuation.onTermination = { [weak self] termination in
            guard case .cancelled = termination else { return }
            Task { await self?.stop() }
        }
        switch client {
        case .events: receive(.start)
        case .socket: receiveSocket(.start)
        }
        return stream
    }

    public func networkChanged() {
        guard started, !stopped else { return }
        switch client {
        case .events: receive(.networkChanged)
        case .socket: receiveSocket(.networkChanged)
        }
    }

    public func stop() {
        guard !stopped else { return }
        switch client {
        case .events: receive(.stop)
        case .socket: receiveSocket(.stop)
        }
        stopped = true
    }

    // The actor starts each command before it accepts the next input.
    private func receive(_ input: RelayEventStreamInput) {
        guard !stopped, case .events(let machine, let opener, let fetcher) = client else { return }
        for command in machine.handle(input: input) {
            switch command {
            case .fetchSnapshot(let token, let text):
                operations[token] = Task {
                    do {
                        let url = try Self.requestURL(text)
                        let response = try await fetcher.fetch(url)
                        guard !Task.isCancelled else { return }
                        operations[token] = nil
                        receive(.snapshotResponse(token: token, status: UInt16(clamping: response.status), body: response.body))
                    } catch {
                        guard !Task.isCancelled else { return }
                        operations[token] = nil
                        receive(.snapshotFailed(token: token))
                    }
                }
            case .openStream(let token, let text, let lastID):
                operations[token] = Task {
                    do {
                        let url = try Self.requestURL(text)
                        let response = try await opener.open(url, lastEventID: lastID)
                        if !Task.isCancelled {
                            receive(.streamResponse(token: token, status: UInt16(clamping: response.status)))
                            do {
                                for try await line in response.lines {
                                    guard !Task.isCancelled else { break }
                                    receive(.line(token: token, line: line))
                                }
                            } catch {
                                // The stream end input also covers a read error.
                            }
                        }
                        await Self.close(response.lines)
                        guard !Task.isCancelled else { return }
                        operations[token] = nil
                        receive(.streamEnded(token: token))
                    } catch {
                        guard !Task.isCancelled else { return }
                        operations[token] = nil
                        receive(.streamFailed(token: token))
                    }
                }
            case .startTimer(let token, let seconds): startTimer(token: token, seconds: seconds)
            case .cancel(let token): cancel(token)
            case .update(let update): send(update)
            }
        }
    }

    private func receiveSocket(_ input: RelaySocketIoInput) {
        guard !stopped, case .socket(let machine, let http) = client else { return }
        for command in machine.handle(input: input) {
            switch command {
            case .get(let token, let text, let timeout):
                request(token: token) { try await http.get(Self.requestURL(text), timeout: timeout) }
            case .post(let token, let text, let body, let timeout):
                request(token: token) { try await http.post(Self.requestURL(text), body: body, timeout: timeout) }
            case .startTimer(let token, let seconds): startTimer(token: token, seconds: seconds)
            case .cancel(let token): cancel(token)
            case .update(let update): send(update)
            }
        }
    }

    private func request(
        token: UInt64, operation: @escaping @Sendable () async throws -> (status: Int, body: Data)
    ) {
        operations[token] = Task {
            do {
                let response = try await operation()
                guard !Task.isCancelled else { return }
                operations[token] = nil
                receiveSocket(.httpResponse(token: token, status: UInt16(clamping: response.status), body: response.body))
            } catch {
                guard !Task.isCancelled else { return }
                operations[token] = nil
                receiveSocket(.httpFailed(token: token))
            }
        }
    }

    private func startTimer(token: UInt64, seconds: UInt32) {
        operations[token] = Task {
            do { try await sleep(.seconds(seconds)) } catch { return }
            guard !Task.isCancelled else { return }
            operations[token] = nil
            switch client {
            case .events: receive(.timerFired(token: token))
            case .socket: receiveSocket(.timerFired(token: token))
            }
        }
    }

    private func cancel(_ token: UInt64) {
        operations.removeValue(forKey: token)?.cancel()
    }

    private func send(_ update: RelayUpdate) {
        continuation?.yield(update)
        if case .status(.stopped) = update {
            stopped = true
            continuation?.finish()
            continuation = nil
        }
    }

    private static func requestURL(_ text: String) throws -> URL {
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme), let host = url.host, !host.isEmpty else {
            throw URLError(.badURL)
        }
        return url
    }

    /// A canceled read terminates the line stream and cancels its transport.
    private static func close(_ lines: AsyncThrowingStream<String, Error>) async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                do { for try await _ in lines {} } catch {}
            }
            group.cancelAll()
        }
    }
}
