#if os(iOS)
import Foundation
import RainbrookCore

/// Reads cover bytes without the URLSession cache or cookies.
struct URLSessionCoverHTTP: CoverHTTP {
    private static let chunkSize = 65_536
    private let session: URLSession

    init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: configuration)
    }

    func get(_ url: URL, headers: [String: String], maximumBytes: Int, allowsConstrained: Bool) async throws
        -> CoverHTTPResponse {
        do {
            return try await response(url, headers: headers, maximumBytes: maximumBytes, allowsConstrained: allowsConstrained)
        } catch let error as URLError where error.networkUnavailableReason == .constrained {
            throw CoverHTTPConstrainedError()
        }
    }

    private func response(_ url: URL, headers: [String: String], maximumBytes: Int, allowsConstrained: Bool) async throws
        -> CoverHTTPResponse {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.allHTTPHeaderFields = headers
        request.allowsConstrainedNetworkAccess = allowsConstrained
        let (bytes, response) = try await session.bytes(for: request)
        let dataTask = bytes.task
        defer { dataTask.cancel() }
        guard let response = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        let body: Data
        do {
            if response.statusCode == 200 {
                guard response.expectedContentLength <= Int64(maximumBytes) else {
                    throw URLError(.dataLengthExceedsMaximum)
                }
                body = try await withTaskCancellationHandler {
                    try await readBody(bytes, maximumBytes: maximumBytes)
                } onCancel: {
                    dataTask.cancel()
                }
            } else {
                body = Data()
            }
            try Task.checkCancellation()
        } catch let error as URLError where error.networkUnavailableReason == .constrained {
            throw error
        } catch {
            throw CoverHTTPBodyError(status: response.statusCode)
        }
        return CoverHTTPResponse(status: response.statusCode,
                                 etag: response.value(forHTTPHeaderField: "ETag"),
                                 lastModified: response.value(forHTTPHeaderField: "Last-Modified"),
                                 cacheControl: response.value(forHTTPHeaderField: "Cache-Control"), body: body)
    }

    private func readBody(_ bytes: URLSession.AsyncBytes, maximumBytes: Int) async throws -> Data {
        var body = Data()
        var chunk: [UInt8] = []
        chunk.reserveCapacity(Self.chunkSize)
        for try await byte in bytes {
            chunk.append(byte)
            if chunk.count == Self.chunkSize {
                try Task.checkCancellation()
                guard body.count + chunk.count <= maximumBytes else { throw URLError(.dataLengthExceedsMaximum) }
                body.append(contentsOf: chunk)
                chunk.removeAll(keepingCapacity: true)
            }
        }
        try Task.checkCancellation()
        guard body.count + chunk.count <= maximumBytes else { throw URLError(.dataLengthExceedsMaximum) }
        body.append(contentsOf: chunk)
        return body
    }
}
#endif
