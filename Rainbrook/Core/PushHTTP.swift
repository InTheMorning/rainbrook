import Foundation
import MusicIndexFFI
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct PushHTTPResponse: Sendable {
    public let status: UInt16
    public let retryAfter: String?
    public let body: Data

    public init(status: UInt16, retryAfter: String? = nil, body: Data = Data()) {
        self.status = status
        self.retryAfter = retryAfter
        self.body = body
    }
}

public protocol PushHTTP: Sendable {
    /// Sends the request and follows no redirect.
    func send(_ request: URLRequest) async throws -> PushHTTPResponse
}

/// Makes the request of a `Send` effect (musicindex ADR 0172 R-PUSH-10 item 1).
func pushRequest(method: PushMethod, url: URL, body: String?, bearer: String?) -> URLRequest {
    var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
    request.httpMethod = switch method {
    case .get: "GET"
    case .post: "POST"
    case .put: "PUT"
    case .delete: "DELETE"
    }
    request.httpShouldHandleCookies = false
    if let body {
        request.httpBody = Data(body.utf8)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    }
    if let bearer { request.setValue("Bearer " + bearer, forHTTPHeaderField: "Authorization") }
    return request
}
