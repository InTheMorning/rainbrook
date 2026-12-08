import Foundation
import MusicIndexFFI

public protocol PrivateFeedHTTP: Sendable {
    func get(_ url: URL, headers: [String: String]) async throws -> PrivateFeedHTTPResponse
}

public struct PrivateFeedHTTPResponse: Sendable {
    public let status: Int
    public let etag: String?
    public let lastModified: String?
    public let body: Data

    public init(status: Int, etag: String? = nil, lastModified: String? = nil, body: Data = Data()) {
        self.status = status
        self.etag = etag
        self.lastModified = lastModified
        self.body = body
    }
}

public enum PrivateFeedFetchError: Error, Equatable, Sendable {
    case unreadable, noMedium, noAudioEnclosure, network

    public var text: String {
        switch self {
        case .unreadable: PrivateFeedText.unreadable
        case .noMedium: PrivateFeedText.noMedium
        case .noAudioEnclosure: PrivateFeedText.noAudioEnclosure
        case .network: PrivateFeedText.network
        }
    }
}

public struct PrivateFeedFetchOutcome: Sendable {
    public let source: PrivateFeedSource
    public let feed: PrivateFeed?
    public let error: PrivateFeedFetchError?
    public let skipped: Bool
}

public actor PrivateFeedFetcher {
    private let http: any PrivateFeedHTTP
    private var attempts: [String: PrivateFeedSource] = [:]

    public init(http: any PrivateFeedHTTP) { self.http = http }

    public func add(url: String, now: Date) async throws -> PrivateFeedFetchOutcome {
        let outcome = await fetch(source: PrivateFeedSource(url: url), now: now, adding: true)
        if let error = outcome.error { throw error }
        return outcome
    }

    public func refresh(source: PrivateFeedSource, now: Date) async -> PrivateFeedFetchOutcome {
        let latest = attempts[source.url]
        let current = (latest?.lastFetch ?? .distantPast) > (source.lastFetch ?? .distantPast) ? latest! : source
        if let lastFetch = current.lastFetch, now.timeIntervalSince(lastFetch) < 3600 {
            return PrivateFeedFetchOutcome(source: current, feed: nil, error: nil, skipped: true)
        }
        return await fetch(source: current, now: now, adding: false)
    }

    private func fetch(source: PrivateFeedSource, now: Date, adding: Bool) async -> PrivateFeedFetchOutcome {
        var updated = source
        updated.lastFetch = now
        updated.lastResult = .failed
        attempts[source.url] = updated
        func outcome(_ feed: PrivateFeed? = nil, error: PrivateFeedFetchError? = nil) -> PrivateFeedFetchOutcome {
            attempts[source.url] = updated
            return PrivateFeedFetchOutcome(source: updated, feed: feed, error: error, skipped: false)
        }
        guard let url = URL(string: source.url), url.scheme?.lowercased() == "https", url.host != nil else {
            return outcome(error: .unreadable)
        }
        var headers: [String: String] = [:]
        if !adding {
            headers["If-None-Match"] = source.etag
            headers["If-Modified-Since"] = source.lastModified
        }
        let response: PrivateFeedHTTPResponse
        do { response = try await http.get(url, headers: headers) }
        catch { return outcome(error: .network) }
        if response.status == 304, !adding {
            updated.lastResult = .notModified
            return outcome()
        }
        guard response.status == 200 else { return outcome(error: .network) }
        updated.etag = response.etag
        updated.lastModified = response.lastModified
        guard let text = String(data: response.body, encoding: .utf8) else { return outcome(error: .unreadable) }
        do {
            let feed = try parsePrivateFeed(text: text, url: source.url)
            updated.lastResult = adding ? .added : .changed
            return outcome(feed)
        } catch PrivateFeedError.NoMedium { return outcome(error: .noMedium) }
        catch PrivateFeedError.NoAudioEnclosure { return outcome(error: .noAudioEnclosure) }
        catch { return outcome(error: .unreadable) }
    }
}
