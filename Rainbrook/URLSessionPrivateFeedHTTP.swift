#if os(iOS)
import Foundation
#if SWIFT_PACKAGE
import RainbrookCore
#endif

struct URLSessionPrivateFeedHTTP: PrivateFeedHTTP {
    func get(_ url: URL, headers: [String: String]) async throws -> PrivateFeedHTTPResponse {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpShouldHandleCookies = false
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        let (body, response) = try await URLSession.shared.data(for: request, delegate: PrivateFeedRedirects())
        guard let response = response as? HTTPURLResponse,
              response.url?.scheme?.lowercased() == "https" else { throw URLError(.badServerResponse) }
        return PrivateFeedHTTPResponse(status: response.statusCode,
                                       etag: response.value(forHTTPHeaderField: "ETag"),
                                       lastModified: response.value(forHTTPHeaderField: "Last-Modified"), body: body)
    }
}

private final class PrivateFeedRedirects: NSObject, URLSessionTaskDelegate {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        guard request.url?.scheme?.lowercased() == "https" else { completionHandler(nil); return }
        var redirected = request
        redirected.httpShouldHandleCookies = false
        completionHandler(redirected)
    }
}
#endif
