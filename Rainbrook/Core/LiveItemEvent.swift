import Foundation
import MusicIndexFFI

/// Sends GET and gives the URL of the response after each redirect (relay ADR 0015 R-MI-2).
public protocol DocumentFetching: Sendable {
    func fetchDocument(_ url: URL) async throws -> (status: Int, body: Data, url: URL)
}

/// ADR 0032 §The live value of a live item: the relay event of a live item.
public struct LiveItemEvent: Equatable, Sendable {
    public let event: RelayEvent
    /// The source that the discovery document gives. Nil: rule 3 selects the source.
    public let source: LiveSourceSelection?

    /// What the app does for the live values of a live item.
    public enum Plan: Equatable, Sendable {
        /// The live item has no live value that the app can read.
        case none
        /// A `socket.io` value. The app reads it as it reads a station event.
        case event(LiveItemEvent)
        /// A `musicindex` value. The app reads the document at the URL. The fallback is the first `socket.io` value.
        case document(URL, fallback: LiveItemEvent?)
    }

    /// Item 13: `selectLiveValue` of musicindex-lib selects the value.
    public static func plan(values: [LiveValueTag]) -> Plan {
        guard let selected = selectLiveValue(values: values) else { return .none }
        let fallback = values.first { selectLiveValue(values: [$0])?.protocol == .socketIo }.flatMap { event(uri: $0.uri) }
        switch selected.protocol {
        case .socketIo:
            return fallback.map(Plan.event) ?? .none
        case .musicIndex:
            guard let url = URL(string: selected.uri) else { return fallback.map(Plan.event) ?? .none }
            return .document(url, fallback: fallback)
        }
    }

    /// Item 14: reads the document. A transport error gives the fallback.
    public static func resolve(
        document url: URL, fallback: LiveItemEvent?, fetcher: any DocumentFetching
    ) async -> LiveItemEvent? {
        do {
            let response = try await fetcher.fetchDocument(url)
            return resolve(status: response.status, body: response.body, documentURL: response.url, fallback: fallback)
        } catch {
            return fallback
        }
    }

    /// Items 14 and 15: the event of a document response.
    public static func resolve(status: Int, body: Data, documentURL: URL, fallback: LiveItemEvent?) -> LiveItemEvent? {
        // relay ADR 0015 R-MI-2: an unknown event has no live data. The app uses the static podcast:value.
        if status == 404, isEventNotFound(body) { return nil }
        guard status == 200, let text = String(data: body, encoding: .utf8),
              let document = try? parseLiveItemDocument(body: text, documentUrl: documentURL.absoluteString),
              let value = event(document: document)
        else { return fallback }
        return value
    }

    /// Item 15: a reserved event has the display routes and uses the relay. An other event uses Socket.IO.
    public static func event(document: LiveItemDocument) -> LiveItemEvent? {
        // The Socket.IO address gives the origin and the polling URL of ADR 0032 rule 5.
        guard let base = try? parseRelayEvent(uri: document.socketIoUrl), base.eventId == document.eventId else {
            return nil
        }
        let reserved = document.displayUrl != nil && document.displayEventsUrl != nil
        let event = RelayEvent(
            origin: base.origin, eventId: document.eventId, form: reserved ? .liveItems : .eventQuery,
            displayUrl: document.displayUrl ?? base.displayUrl,
            displayEventsUrl: document.displayEventsUrl ?? base.displayEventsUrl,
            metadataUrl: document.metadataUrl, valueEventsUrl: document.eventsUrl,
            socketIoPollingUrl: base.socketIoPollingUrl
        )
        return LiveItemEvent(event: event, source: reserved ? .relay : .socketIO)
    }

    private static func event(uri: String) -> LiveItemEvent? {
        (try? parseRelayEvent(uri: uri)).map { LiveItemEvent(event: $0, source: nil) }
    }

    private static func isEventNotFound(_ body: Data) -> Bool {
        let object = try? JSONSerialization.jsonObject(with: body) as? [String: Any]
        return object?["error"] as? String == "event_not_found"
    }
}
