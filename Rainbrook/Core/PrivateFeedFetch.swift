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

/// Runs the HTTP call that the crate supplies.
public struct PrivateFeedHTTPRunner: Sendable {
    private let http: any PrivateFeedHTTP

    public init(http: any PrivateFeedHTTP) { self.http = http }

    public func run(_ step: PrivateFeedStep) async -> PrivateFeedOutcome {
        switch step {
        case .done(let outcome): return outcome
        case .request(let request):
            let response: PrivateFeedResponse
            do {
                guard let url = URL(string: request.url) else { throw URLError(.badURL) }
                let headers = Dictionary(request.headers.map { ($0.name, $0.value) }, uniquingKeysWith: { _, last in last })
                let result = try await http.get(url, headers: headers)
                response = .http(status: UInt16(clamping: result.status), etag: result.etag,
                                 lastModified: result.lastModified, body: result.body)
            } catch {
                response = .networkFailed
            }
            return privateFeedFinish(request: request, response: response)
        }
    }
}

extension PrivateFeedFetchError: Error {}
