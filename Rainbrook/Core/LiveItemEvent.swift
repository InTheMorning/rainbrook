import Foundation
import MusicIndexFFI

/// Sends GET and gives the URL of the response after each redirect (relay ADR 0015 R-MI-2).
public protocol DocumentFetching: Sendable {
    func fetchDocument(_ url: URL) async throws -> (status: Int, body: Data, url: URL)
}

/// ADR 0032 §The live value of a live item: the fetch of the document. The rules are in relay-client.
extension LiveItemEvent {
    /// Item 14: reads the document. A transport error gives the fallback.
    public static func resolve(
        document url: URL, fallback: LiveItemEvent?, fetcher: any DocumentFetching
    ) async -> LiveItemEvent? {
        do {
            let response = try await fetcher.fetchDocument(url)
            guard let status = UInt16(exactly: response.status) else { return fallback }
            return resolveLiveItemDocument(
                status: status, body: response.body, documentUrl: response.url.absoluteString, fallback: fallback
            )
        } catch {
            return fallback
        }
    }
}
