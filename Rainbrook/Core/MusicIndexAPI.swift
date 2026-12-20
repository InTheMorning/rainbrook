import Foundation
import MusicIndexFFI
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// ADR 0037 §The data source item 4: HTTP calls also give the `Retry-After` header.
public protocol MusicIndexHTTP: Sendable {
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data)
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data)
}

/// Makes a JSON request for the browser. The relay uses its own request function.
public func musicIndexPOSTRequest(_ url: URL, json: String) -> URLRequest {
    var request = URLRequest(url: url)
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

/// ADR 0037 §The data source items 4 and 5.
public actor MusicIndexClient {
    public static let defaultBase = URL(string: "https://api.musicindex.org")!

    /// The launch argument that sets the base address for a test run, for example
    /// `-rainbrook.musicIndexAPIBase http://192.168.1.20:8008`. Operator choice, 2026-12-09, in
    /// `docs/tasks/test-tools-task-001-api-base-argument.md`.
    public static let baseArgumentKey = "rainbrook.musicIndexAPIBase"

    /// The base address that the app uses, and the argument value that it did not accept.
    public struct BaseChoice: Equatable, Sendable {
        public let base: URL
        public let rejected: String?
    }

    /// Gives the base address from the launch argument. Only a debug build reads the argument. A release build
    /// always gets `defaultBase`. A value that is not an absolute `http` or `https` address with a host gives
    /// `defaultBase` and the rejected value.
    public static func base(argument: String?, debugBuild: Bool) -> BaseChoice {
        guard debugBuild, let argument else { return BaseChoice(base: defaultBase, rejected: nil) }
        guard let url = URL(string: argument), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", let host = url.host, !host.isEmpty
        else { return BaseChoice(base: defaultBase, rejected: argument) }
        return BaseChoice(base: url, rejected: nil)
    }
    public nonisolated let http: any MusicIndexHTTP
    public nonisolated let base: URL
    private var stoppedUntil: Double?
    /// The options of the last answer with status 200. Null before that answer.
    private(set) var cachedNodeOptions: NodeOptions?
    private var nodeOptionsTask: Task<NodeOptions, Never>?
    /// True while a read of the options is open. The tests wait for its end.
    var isReadingNodeOptions: Bool { nodeOptionsTask != nil }
    private let savedFilter: SavedCatalogFilter?

    public init(http: any MusicIndexHTTP, base: URL = defaultBase, savedFilter: SavedCatalogFilter? = nil) {
        self.http = http
        self.base = base
        self.savedFilter = savedFilter
    }

    private func filterSource() async -> SavedCatalogFilter {
        if let savedFilter { return savedFilter }
        return await SavedCatalogFilter.shared
    }

    /// ADR 0047 §The value of an on-demand item: reads the value recipients of one track through the shared HTTP
    /// pause. The lib makes the URL and decodes the answer. The lib gives no URL for a local key (ADR 0045 item 7),
    /// so a local key does not reach HTTP. A failed read gives nil. `group` is the medium group of the queue item or
    /// the record: a podcast item reads its value in the group podcast (musicindex ADR 0149 R-PODSEARCH-5).
    public func trackValue(feedGuid: String, trackGuid: String, group: MediumGroup, playID: String,
                           now: Double) async -> BoostTrackValue? {
        guard let address = boostTrackValueUrl(base: base.absoluteString, feedGuid: feedGuid, trackGuid: trackGuid,
                                               group: group),
              let url = URL(string: address),
              let answer = try? await response(url: url, now: now), answer.status == 200 else { return nil }
        return boostReadTrackValue(bytes: answer.body, playId: playID)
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
        let task = Task { await self.fetchNodeOptions(now: now) }
        nodeOptionsTask = task
        return await task.value
    }

    private func fetchNodeOptions(now: Double) async -> NodeOptions {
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
        if !successful, let cachedNodeOptions {
            nodeOptionsTask = nil
            return cachedNodeOptions
        }
        let source = await filterSource()
        await source.setFields(options.filterFields)
        if successful { cachedNodeOptions = options }
        nodeOptionsTask = nil
        return options
    }

    private func response(url: URL, now: Double) async throws -> (status: Int, retryAfter: String?, body: Data) {
        if let stoppedUntil, now < stoppedUntil { throw MusicIndexError.stopped(untilSeconds: stoppedUntil) }
        let answer = try await http.get(url)
        if answer.status == 429 {
            let until = now + RetryAfter.seconds(header: answer.retryAfter)
            stoppedUntil = until
            throw MusicIndexError.stopped(untilSeconds: until)
        }
        return answer
    }
}

/// ADR 0037 §The data source item 4: integer seconds, with 30 s for an invalid header.
/// Inference: the HTTP date form is not necessary, because stophammer sends no header on 2026-12-02.
public enum RetryAfter {
    public static func seconds(header: String?) -> Double {
        let trimmed = header?.trimmingCharacters(in: .whitespaces)
        let seconds = trimmed.flatMap { Int($0) }.map { max(0, $0) } ?? 30
        return Double(seconds)
    }
}

extension PlayFeed {
    /// The value payload of an on-demand play. The play gives it only when the feed read gave a result: status 200
    /// and a data object (musicindex ADR 0117 R-CORE-1).
    public static func playPayload(feed: PlayFeed?, value: BoostTrackValue?) -> RelayValuePayload? {
        feed == nil ? nil : value?.payload
    }
}
