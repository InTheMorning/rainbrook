import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The rules of the live item event are in relay-client/cases/live-item-cases.json. This test covers the fetch and
/// the three results of a read.
final class LiveItemEventTests: XCTestCase {
    private let id = "AbCdEfGhIjKlMnOpQrStUv"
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

    private var documentURL: URL { URL(string: documentURI)! }

    func testReadUsesTheURLAfterRedirects() async {
        let redirected = URL(string: "https://relay.example.org/v1/liveitems/\(id)")!
        let read = await LiveItemEvent.read(
            document: documentURL, fetcher: FakeDocuments(result: .success((200, document, redirected)))
        )
        guard case .event(let value) = read else { return XCTFail("expected an event, got \(read)") }
        XCTAssertEqual(value.event.origin, "https://relay.example.org")
        XCTAssertEqual(value.source, .relay)
    }

    /// ADR 0032 item 14: the relay has no such event. musicindex ADR 0150 R-LIVEORDER-1 item 5 changes the value.
    func testEventNotFoundGivesNoEvent() async {
        let body = Data(#"{"error":"event_not_found"}"#.utf8)
        let read = await LiveItemEvent.read(
            document: documentURL, fetcher: FakeDocuments(result: .success((404, body, documentURL)))
        )
        XCTAssertEqual(read, .noEvent)
    }

    /// musicindex ADR 0150 R-LIVEORDER-1 item 4: a document that fails to load is one failed connection.
    func testTransportErrorAndOtherAnswersAreFailedReads() async {
        let transport = await LiveItemEvent.read(
            document: documentURL, fetcher: FakeDocuments(result: .failure(URLError(.timedOut)))
        )
        XCTAssertEqual(transport, .failed)
        let server = await LiveItemEvent.read(
            document: documentURL, fetcher: FakeDocuments(result: .success((500, Data(), documentURL)))
        )
        XCTAssertEqual(server, .failed)
        let html = await LiveItemEvent.read(
            document: documentURL, fetcher: FakeDocuments(result: .success((200, Data("<html>".utf8), documentURL)))
        )
        XCTAssertEqual(html, .failed)
    }
}

private struct FakeDocuments: DocumentFetching {
    let result: Result<(Int, Data, URL), URLError>

    func fetchDocument(_ url: URL) async throws -> (status: Int, body: Data, url: URL) {
        let value = try result.get()
        return (value.0, value.1, value.2)
    }
}
