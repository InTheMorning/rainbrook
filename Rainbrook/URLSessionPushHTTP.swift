#if os(iOS)
import Foundation
import RainbrookCore

/// Sends the push requests with no cookies and no cache on the disk, because an answer can hold the secret.
struct URLSessionPushHTTP: PushHTTP {
    private static let session = URLSession(configuration: .ephemeral)

    func send(_ request: URLRequest) async throws -> PushHTTPResponse {
        let (body, response) = try await Self.session.data(for: request, delegate: NoRedirects())
        guard let response = response as? HTTPURLResponse, let status = UInt16(exactly: response.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return PushHTTPResponse(status: status, retryAfter: response.value(forHTTPHeaderField: "Retry-After"),
                                body: body)
    }
}

/// A redirect could send the secret to a different host.
private final class NoRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}
#endif
