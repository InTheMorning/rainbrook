import Foundation
import MusicIndexFFI
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// ADR 0057 §The data source item 4: HTTP calls also give the `Retry-After` header.
public protocol MusicIndexHTTP: Sendable {
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data)
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data)
}

/// Makes a read request for the index. It fails after 15 s with no data (musicindex ADR 0125 R-API-4 item 3).
public func musicIndexGETRequest(_ url: URL) -> URLRequest {
    URLRequest(url: url, timeoutInterval: 15)
}

/// Makes a JSON request for the browser. The relay uses its own request function.
public func musicIndexPOSTRequest(_ url: URL, json: String) -> URLRequest {
    var request = musicIndexGETRequest(url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = Data(json.utf8)
    return request
}

public enum MusicIndexError: Error, Equatable, Sendable {
    case stopped(untilSeconds: Double)
    case status(Int)
    case privateItem
}

/// ADR 0057 §The data source items 4 and 5.
public actor MusicIndexClient {
    /// The launch argument that sets the base address for a test run, for example
    /// `-rainbrook.musicIndexAPIBase http://192.168.1.20:8008`. Operator choice, 2026-12-09, in
    /// `docs/tasks/test-tools-task-001-api-base-argument.md`.
    public static let baseArgumentKey = "rainbrook.musicIndexAPIBase"

    /// The base address that the app uses, and the argument value that it did not accept.
    public struct BaseChoice: Equatable, Sendable {
        public let base: URL
        public let rejected: String?
    }

    public static func base(argument: String?, debugBuild: Bool,
                            fallback: URL = URL(string: defaultNode())!) -> BaseChoice {
        guard debugBuild, let argument else { return BaseChoice(base: fallback, rejected: nil) }
        guard let address = try? checkNodeAddress(text: argument), let url = URL(string: address)
        else { return BaseChoice(base: fallback, rejected: argument) }
        return BaseChoice(base: url, rejected: nil)
    }

    private final class BaseAddress: @unchecked Sendable {
        private let lock = NSLock()
        private var value: URL

        init(_ value: URL) { self.value = value }
        func read() -> URL { lock.withLock { value } }
        func write(_ value: URL) { lock.withLock { self.value = value } }
    }

    public nonisolated let http: any MusicIndexHTTP
    private let baseAddress: BaseAddress
    public nonisolated var base: URL { baseAddress.read() }
    private var baseGeneration = 0
    private var stoppedUntil: Double?
    /// The options of the last answer with status 200. Null before that answer.
    private(set) var cachedNodeOptions: NodeOptions?
    private var nodeOptionsTask: Task<NodeOptions, Never>?
    /// True while a read of the options is open. The tests wait for its end.
    var isReadingNodeOptions: Bool { nodeOptionsTask != nil }
    private let savedFilter: SavedCatalogFilter?

    public init(http: any MusicIndexHTTP, base: URL = URL(string: defaultNode())!, savedFilter: SavedCatalogFilter? = nil) {
        self.http = http
        baseAddress = BaseAddress(base)
        self.savedFilter = savedFilter
    }

    public func setBase(_ base: URL) {
        guard base != self.base else { return }
        baseAddress.write(base)
        baseGeneration += 1
        stoppedUntil = nil
        cachedNodeOptions = nil
        nodeOptionsTask?.cancel()
        nodeOptionsTask = nil
    }

    private func filterSource() async -> SavedCatalogFilter {
        if let savedFilter { return savedFilter }
        return await SavedCatalogFilter.shared
    }

    /// Reads the value and media of one track through the shared HTTP pause.
    /// The crate makes the URL and decodes each result. A local key gives no URL.
    public func trackValue(feedGuid: String, trackGuid: String, group: MediumGroup, playID: String,
                           now: Double) async -> (value: BoostTrackValue?, media: TrackMedia?) {
        guard let address = boostTrackValueUrl(base: base.absoluteString, feedGuid: feedGuid, trackGuid: trackGuid,
                                               group: group),
              let url = URL(string: address),
              let answer = try? await response(url: url, now: now), answer.status == 200 else { return (nil, nil) }
        return (boostReadTrackValue(bytes: answer.body, playId: playID), readTrackMedia(bytes: answer.body))
    }

    /// Reads the feed of a play, in the medium group of the queue item or the record (musicindex ADR 0149
    /// R-PODSEARCH-5 item 4). The crate makes the URL and reads the body (musicindex ADR 0117 R-CORE-1). It gives no
    /// URL for a local key (ADR 0045 item 7), so a local key does not reach HTTP. A status that is not 200 throws.
    /// Nil when the body has no data object.
    public func playFeed(guid: String, group: MediumGroup, now: Double) async throws -> PlayFeed? {
        guard let address = playFeedUrl(baseUrl: base.absoluteString, feedGuid: guid, group: group),
              let url = URL(string: address) else { throw MusicIndexError.privateItem }
        let answer = try await response(url: url, now: now)
        guard answer.status == 200 else { throw MusicIndexError.status(answer.status) }
        return readPlayFeed(body: answer.body)
    }

    /// Reads the node options one time through the shared HTTP pause. After a failed read, the next call reads again.
    public func readNodeOptions(now: Double) async -> NodeOptions {
        if let cachedNodeOptions { return cachedNodeOptions }
        return await refreshNodeOptions(now: now)
    }

    /// Reads the node options again, because the node can change while the app runs. A failed read keeps the known
    /// options.
    public func refreshNodeOptions(now: Double) async -> NodeOptions {
        if let nodeOptionsTask { return await nodeOptionsTask.value }
        let generation = baseGeneration
        let task = Task { await self.fetchNodeOptions(now: now, generation: generation) }
        nodeOptionsTask = task
        return await task.value
    }

    private func fetchNodeOptions(now: Double, generation: Int) async -> NodeOptions {
        guard generation == baseGeneration else { return nodeOptions(status: 0, body: Data()) }
        let options: NodeOptions
        var successful = false
        do {
            let url = URL(string: nodeOptionsUrl(baseUrl: base.absoluteString))!
            let answer = try await response(url: url, now: now)
            options = nodeOptions(status: UInt16(clamping: answer.status), body: answer.body)
            // The crate gives the default options for a body that it cannot read, so the app examines the body.
            successful = answer.status == 200 && (try? JSONSerialization.jsonObject(with: answer.body)) is [String: Any]
        } catch {
            options = nodeOptions(status: 0, body: Data())
        }
        guard generation == baseGeneration else { return options }
        if !successful, let cachedNodeOptions {
            nodeOptionsTask = nil
            return cachedNodeOptions
        }
        let source = await filterSource()
        guard generation == baseGeneration else { return options }
        await source.setFields(options.filterFields)
        guard generation == baseGeneration else { return options }
        if successful { cachedNodeOptions = options }
        nodeOptionsTask = nil
        return options
    }

    private func response(url: URL, now: Double) async throws -> (status: Int, retryAfter: String?, body: Data) {
        if let stoppedUntil, now < stoppedUntil { throw MusicIndexError.stopped(untilSeconds: stoppedUntil) }
        let generation = baseGeneration
        let answer = try await http.get(url)
        if answer.status == 429 {
            let until = now + RetryAfter.seconds(header: answer.retryAfter)
            if generation == baseGeneration { stoppedUntil = until }
            throw MusicIndexError.stopped(untilSeconds: until)
        }
        return answer
    }
}

/// ADR 0057 §The data source item 4: integer seconds, with 30 s for an invalid header.
/// Inference: the HTTP date form is not necessary, because stophammer sends no header on 2026-12-02.
public enum RetryAfter {
    public static func seconds(header: String?) -> Double {
        let trimmed = header?.trimmingCharacters(in: .whitespaces)
        let seconds = trimmed.flatMap { Int($0) }.map { max(0, $0) } ?? 30
        return Double(seconds)
    }
}
