import Foundation
import MusicIndexFFI

/// Runs the search effects. The crate owns the search list (musicindex ADR 0125).
public actor SearchListRunner {
    public var views: AsyncStream<SearchListView> {
        let (stream, continuation) = AsyncStream.makeStream(of: SearchListView.self)
        self.continuation?.finish()
        self.continuation = continuation
        continuation.yield(list.view())
        return stream
    }

    private var continuation: AsyncStream<SearchListView>.Continuation?
    private let list: SearchList
    private let http: any MusicIndexHTTP
    private let clock: @Sendable () -> UInt64
    private let sleep: @Sendable (Duration) async throws -> Void
    private var operations: [UUID: Task<Void, Never>] = [:]

    public init(
        http: any MusicIndexHTTP, base: URL, options: SearchListOptions,
        clock: @escaping @Sendable () -> UInt64 = SearchListRunner.nowMs,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.http = http
        self.list = SearchList(baseUrl: base.absoluteString, options: options)
        self.clock = clock
        self.sleep = sleep
    }

    deinit {
        for task in operations.values { task.cancel() }
        continuation?.finish()
    }

    public nonisolated static func nowMs() -> UInt64 {
        UInt64(ProcessInfo.processInfo.systemUptime * 1_000)
    }

    public func send(_ event: SearchListEvent) {
        let effects = list.update(event: event)
        for effect in effects { run(effect) }
        continuation?.yield(list.view())
        if case .closed = event {
            for task in operations.values { task.cancel() }
            operations.removeAll()
        }
    }

    private func run(_ effect: SearchListEffect) {
        let token = UUID()
        switch effect {
        case .send(let request, let text):
            operations[token] = Task {
                do {
                    guard let url = URL(string: text) else { throw URLError(.badURL) }
                    let response = try await http.get(url)
                    guard !Task.isCancelled else { return }
                    operations[token] = nil
                    send(.response(request: request, status: UInt16(clamping: response.status),
                                   retryAfter: response.retryAfter, body: response.body, nowMs: clock()))
                } catch {
                    guard !Task.isCancelled else { return }
                    operations[token] = nil
                    send(.networkFailed(request: request))
                }
            }
        case .wakeAt(let atMs):
            operations[token] = Task {
                let now = clock()
                do { try await sleep(.milliseconds(Int64(clamping: atMs > now ? atMs - now : 0))) }
                catch {
                    operations[token] = nil
                    return
                }
                guard !Task.isCancelled else { return }
                operations[token] = nil
                send(.clock(nowMs: clock()))
            }
        }
    }
}

extension SearchListRowTarget {
    public var route: BrowserRoute {
        switch self {
        case .release(let guid, let title): .release(feedGuid: guid, title: title)
        case .playlist(let guid, let title): .playlist(feedGuid: guid, title: title)
        case .curator(let guid, let name): .curator(feedGuid: guid, name: name)
        case .artistPublisher(let guid, let name): .artistPublisher(feedGuid: guid, name: name)
        }
    }
}

extension SearchListRow {
    public var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
    public var trackGuid: String? { entity == .track ? entityId : nil }
}

extension SearchListScope {
    public var title: String {
        switch self {
        case .releases: "Releases"
        case .tracks: "Tracks"
        case .artists: "Artists"
        case .labels: "Labels"
        }
    }
}

extension SearchListScopeView {
    public var countText: String? {
        guard !rows.isEmpty || !hasMore else { return nil }
        return "\(rows.count)\(hasMore ? "+" : "")"
    }

    public var countLabel: String {
        guard countText != nil else { return scope.title }
        return Self.countLabel(title: scope.title, count: rows.count, hasMore: hasMore)
    }

    /// The VoiceOver name of a scope tab. The English plural rule: "1 result", and "results" for each other count
    /// and for "N or more".
    public static func countLabel(title: String, count: Int, hasMore: Bool) -> String {
        let word = count == 1 && !hasMore ? "result" : "results"
        return "\(title), \(count)\(hasMore ? " or more" : "") \(word)"
    }
}
