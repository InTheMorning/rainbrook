import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The rules of the live item event are in relay-client/cases/live-item-cases.json. This test covers only the fetch.
final class LiveItemEventTests: XCTestCase {
    private let id = "AbCdEfGhIjKlMnOpQrStUv"
    private var socketURI: String { "https://api.musicindex.org/event?event_id=\(id)" }
    private var documentURI: String { "https://api.musicindex.org/v1/liveitems/\(id)" }

    private var document: Data {
        let fields: [String: Any] = [
            "protocol": "musicindex", "version": 1, "event_id": id,
            "metadata_url": "/v1/liveitems/\(id)/metadata", "remote_value_url": "/v1/liveitems/\(id)/remoteValue",
            "events_url": "/v1/liveitems/\(id)/events", "socket_io_url": "/event?event_id=\(id)",
            "display_url": "/v1/liveitems/\(id)/display", "display_events_url": "/v1/liveitems/\(id)/display/events"
        ]
        return try! JSONSerialization.data(withJSONObject: fields)
    }

    private var fallback: LiveItemEvent {
        LiveItemEvent(event: try! parseRelayEvent(uri: socketURI), source: nil)
    }

    func testFetchUsesTheURLAfterRedirectsAndATransportErrorGivesTheFallback() async {
        let redirected = URL(string: "https://relay.example.org/v1/liveitems/\(id)")!
        let read = await LiveItemEvent.resolve(
            document: URL(string: documentURI)!, fallback: fallback,
            fetcher: FakeDocuments(result: .success((200, document, redirected)))
        )
        XCTAssertEqual(read?.event.origin, "https://relay.example.org")
        XCTAssertEqual(read?.source, .relay)
        let failed = await LiveItemEvent.resolve(
            document: URL(string: documentURI)!, fallback: fallback, fetcher: FakeDocuments(result: .failure(URLError(.timedOut)))
        )
        XCTAssertEqual(failed, fallback)
    }
}

private struct FakeDocuments: DocumentFetching {
    let result: Result<(Int, Data, URL), URLError>

    func fetchDocument(_ url: URL) async throws -> (status: Int, body: Data, url: URL) {
        let value = try result.get()
        return (value.0, value.1, value.2)
    }
}
