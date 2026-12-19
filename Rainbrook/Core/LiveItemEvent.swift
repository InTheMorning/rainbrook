import Foundation
import MusicIndexFFI

/// Sends GET and gives the URL of the response after each redirect (relay ADR 0015 R-MI-2).
public protocol DocumentFetching: Sendable {
    func fetchDocument(_ url: URL) async throws -> (status: Int, body: Data, url: URL)
}

/// The result of one read of a live value document.
public enum LiveDocumentRead: Equatable, Sendable {
    /// The document gives this event.
    case event(LiveItemEvent)
    /// ADR 0032 item 14: the relay has no such event. The app uses the static `podcast:value` of the item.
    case noEvent
    /// musicindex ADR 0150 R-LIVEORDER-1: a failed read is a failed connection to the value.
    case failed
}

/// ADR 0032 §The live value of a live item: the fetch of the document. The rules are in relay-client.
extension LiveItemEvent {
    /// Item 14: reads the document. A transport error, a different answer or a document that the crate refuses is a
    /// failed read.
    public static func read(document url: URL, fetcher: any DocumentFetching) async -> LiveDocumentRead {
        do {
            let response = try await fetcher.fetchDocument(url)
            guard let status = UInt16(exactly: response.status) else { return .failed }
            // The crate gives the fallback for each answer that is not an event and not `event_not_found`. This marker
            // is the fallback, so the result tells the two answers apart and the rule stays in the crate.
            let value = resolveLiveItemDocument(
                status: status, body: response.body, documentUrl: response.url.absoluteString, fallback: failedMarker
            )
            switch value {
            case nil: return .noEvent
            case failedMarker?: return .failed
            case let event?: return .event(event)
            }
        } catch {
            return .failed
        }
    }

    /// The crate never gives an event with an empty origin for a document.
    private static let failedMarker = LiveItemEvent(
        event: RelayEvent(
            origin: "", eventId: "", form: .liveItems, displayUrl: "", displayEventsUrl: "", metadataUrl: "",
            valueEventsUrl: "", socketIoPollingUrl: ""
        ),
        source: nil
    )
}
