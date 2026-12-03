import Foundation

public protocol PollingHTTP: Sendable {
    func get(_ url: URL, timeout: TimeInterval) async throws -> (status: Int, body: Data)
    func post(_ url: URL, body: Data, timeout: TimeInterval) async throws -> (status: Int, body: Data)
}

public protocol LiveUpdateClient: Actor {
    func start() -> AsyncStream<EventStreamUpdate>
    func networkChanged()
    func stop()
}

extension EventStreamClient: LiveUpdateClient {}

public actor SocketIOEventClient: LiveUpdateClient {
    private let pollingURL: URL
    private let namespace: String
    private let eventName: String
    private let http: any PollingHTTP
    private let sleep: @Sendable (Duration) async throws -> Void
    private var continuation: AsyncStream<EventStreamUpdate>.Continuation?
    private var task: Task<Void, Never>?
    private var stopped = false
    private var backoffIndex = 0
    private var cacheValue: UInt64 = 0
    /// The generation of the current connection task. `launch()` increments it.
    private var generation: UInt64 = 0

    public init(
        pollingURL: URL, namespace: String = "/event", eventName: String = "remoteValue",
        http: any PollingHTTP, sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.pollingURL = pollingURL
        self.namespace = namespace
        self.eventName = eventName
        self.http = http
        self.sleep = sleep
    }

    public func start() -> AsyncStream<EventStreamUpdate> {
        let (stream, continuation) = AsyncStream.makeStream(of: EventStreamUpdate.self)
        guard self.continuation == nil, !stopped else { continuation.finish(); return stream }
        self.continuation = continuation
        continuation.onTermination = { [weak self] term in
            if case .cancelled = term { Task { await self?.stop() } }
        }
        continuation.yield(.status(.connecting))
        launch()
        return stream
    }

    public func networkChanged() {
        guard !stopped, continuation != nil else { return }
        task?.cancel()
        // ADR 0038 rule 7: a network change is a gap in the connection, so the caller gets a status other than live.
        continuation?.yield(.status(.connecting))
        launch()
    }

    public func stop() {
        guard !stopped else { return }
        stopped = true
        task?.cancel()
        task = nil
        continuation?.yield(.status(.stopped(.requested)))
        continuation?.finish()
        continuation = nil
    }

    private func launch() {
        task?.cancel()
        // A new generation makes each older connection task stale.
        generation &+= 1
        let current = generation
        task = Task { await run(generation: current) }
    }

    /// True while the task of this generation is the current task and the client runs.
    private func isCurrent(_ connectionGeneration: UInt64) -> Bool {
        !Task.isCancelled && !stopped && connectionGeneration == generation
    }

    private func run(generation connectionGeneration: UInt64) async {
        while isCurrent(connectionGeneration) {
            let connected = await connection(generation: connectionGeneration)
            guard isCurrent(connectionGeneration) else { return }
            if connected { backoffIndex = 0 }
            let wait = EventStreamClient.backoffSeconds[backoffIndex]
            continuation?.yield(.status(.waiting(seconds: wait)))
            do { try await sleep(.seconds(wait)) } catch { return }
            guard isCurrent(connectionGeneration) else { return }
            backoffIndex = min(backoffIndex + 1, EventStreamClient.backoffSeconds.count - 1)
            continuation?.yield(.status(.connecting))
        }
    }

    /// The result of the packets of one polling answer.
    private enum PacketResult {
        case proceed, live, end
    }

    /// Runs one Engine.IO polling connection (ADR 0032 rules 5 and 6).
    /// Gives true when the namespace connect arrived before the end.
    private func connection(generation connectionGeneration: UInt64) async -> Bool {
        var live = false
        do {
            let first = try await http.get(nextURL(sid: nil), timeout: 30)
            guard first.status == 200, isCurrent(connectionGeneration) else { return false }
            let handshake = EngineIOPacket.decodePayload(String(decoding: first.body, as: UTF8.self))
            guard case .open(let open)? = handshake.first else { return false }
            let connect = try await http.post(nextURL(sid: open.sid), body: Data("40\(namespace),".utf8), timeout: 15)
            guard connect.status == 200, isCurrent(connectionGeneration) else { return false }
            // The handshake answer can hold more packets after the open packet.
            var packets = Array(handshake.dropFirst())
            let pollTimeout = (Double(open.pingInterval + open.pingTimeout) / 1000) + 5
            while true {
                switch try await handle(packets, sid: open.sid, generation: connectionGeneration) {
                case .end: return live
                case .live: live = true
                case .proceed: break
                }
                guard isCurrent(connectionGeneration) else { return live }
                let response = try await http.get(nextURL(sid: open.sid), timeout: pollTimeout)
                guard response.status == 200, isCurrent(connectionGeneration) else { return live }
                packets = EngineIOPacket.decodePayload(String(decoding: response.body, as: UTF8.self))
            }
        } catch {
            return live
        }
    }

    /// Handles the packets of one answer in sequence. A stale generation ends the connection with no update.
    private func handle(_ packets: [EngineIOPacket], sid: String, generation connectionGeneration: UInt64) async throws -> PacketResult {
        var result = PacketResult.proceed
        for packet in packets {
            guard isCurrent(connectionGeneration) else { return .end }
            switch packet {
            case .ping:
                let pong = try await http.post(nextURL(sid: sid), body: Data("3".utf8), timeout: 15)
                guard pong.status == 200 else { return .end }
            case .close:
                return .end
            case .message(let message):
                switch SocketIOPacket.parse("4" + message, namespace: namespace) {
                case .connected:
                    result = .live
                    backoffIndex = 0
                    continuation?.yield(.status(.live))
                case .disconnected, .connectError:
                    return .end
                case .event(let name, let data) where name == eventName:
                    continuation?.yield(.event(ServerSentEvent(event: name, id: nil, data: data)))
                default:
                    break
                }
            default:
                break
            }
        }
        return result
    }

    private func nextURL(sid: String?) -> URL {
        var components = URLComponents(url: pollingURL, resolvingAgainstBaseURL: false)!
        var items = components.queryItems ?? []
        if let sid { items.removeAll { $0.name == "sid" }; items.append(URLQueryItem(name: "sid", value: sid)) }
        items.removeAll { $0.name == "t" }
        cacheValue &+= 1
        items.append(URLQueryItem(name: "t", value: String(cacheValue)))
        components.queryItems = items
        return components.url!
    }
}
