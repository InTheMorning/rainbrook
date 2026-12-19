import Foundation
import MusicIndexFFI

/// Sends GET and gives the URL of the response after each redirect (relay ADR 0015 R-MI-2).
public protocol DocumentFetching: Sendable {
    func fetchDocument(_ url: URL) async throws -> (status: Int, body: Data, url: URL)
}

/// ADR 0032 §The live value of a live item: the fetch of the document. The rules are in relay-client.
extension LiveItemEvent {
    /// Item 14 and musicindex ADR 0150 R-LIVEORDER-1: reads the document. The crate gives an event, no event or a
    /// failure. A transport error is a failure.
    public static func read(document url: URL, fetcher: any DocumentFetching) async -> LiveDocumentResult {
        do {
            let response = try await fetcher.fetchDocument(url)
            guard let status = UInt16(exactly: response.status) else { return .failed }
            return readLiveDocument(status: status, body: response.body, documentUrl: response.url.absoluteString)
        } catch {
            return .failed
        }
    }
}
