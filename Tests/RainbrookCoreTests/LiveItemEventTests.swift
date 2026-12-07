import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LiveItemEventTests: XCTestCase {
    private let id = "AbCdEfGhIjKlMnOpQrStUv"
    private var socketURI: String { "https://api.musicindex.org/event?event_id=\(id)" }
    private var documentURI: String { "https://api.musicindex.org/v1/liveitems/\(id)" }

    private func document(reserved: Bool, version: Int = 1) -> Data {
        var fields: [String: Any] = [
            "protocol": "musicindex", "version": version, "event_id": id,
            "metadata_url": "/v1/liveitems/\(id)/metadata", "remote_value_url": "/v1/liveitems/\(id)/remoteValue",
            "events_url": "/v1/liveitems/\(id)/events", "socket_io_url": "/event?event_id=\(id)"
        ]
        if reserved {
            fields["display_url"] = "/v1/liveitems/\(id)/display"
            fields["display_events_url"] = "/v1/liveitems/\(id)/display/events"
        }
        return try! JSONSerialization.data(withJSONObject: fields)
    }

    private var fallback: LiveItemEvent {
        LiveItemEvent(event: try! parseRelayEvent(uri: socketURI), source: nil)
    }

    func testMusicIndexValueGivesTheDocumentAndTheSocketIoFallback() {
        let plan = LiveItemEvent.plan(values: [
            LiveValueTag(uri: socketURI, protocol: "socket.io"), LiveValueTag(uri: documentURI, protocol: "musicindex")
        ])
        XCTAssertEqual(plan, .document(URL(string: documentURI)!, fallback: fallback))
        XCTAssertEqual(fallback.event.form, .eventQuery)
    }

    func testSocketIoValueKeepsTheStationPath() {
        XCTAssertEqual(LiveItemEvent.plan(values: [LiveValueTag(uri: socketURI, protocol: "socket.io")]), .event(fallback))
    }

    func testValueWithNoKnownProtocolGivesNoEvent() {
        XCTAssertEqual(LiveItemEvent.plan(values: []), .none)
        XCTAssertEqual(LiveItemEvent.plan(values: [LiveValueTag(uri: socketURI, protocol: "")]), .none)
    }

    func testReservedEventUsesTheRelayRoutesOfTheDocument() throws {
        let redirected = URL(string: "https://relay.example.org/v1/liveitems/\(id)")!
        let value = try XCTUnwrap(LiveItemEvent.resolve(
            status: 200, body: document(reserved: true), documentURL: redirected, fallback: fallback
        ))
        XCTAssertEqual(value.source, .relay)
        XCTAssertEqual(value.event.form, .liveItems)
        XCTAssertEqual(value.event.eventId, id)
        XCTAssertEqual(value.event.origin, "https://relay.example.org")
        XCTAssertEqual(value.event.displayUrl, "https://relay.example.org/v1/liveitems/\(id)/display")
        XCTAssertEqual(value.event.displayEventsUrl, "https://relay.example.org/v1/liveitems/\(id)/display/events")
        XCTAssertEqual(value.event.metadataUrl, "https://relay.example.org/v1/liveitems/\(id)/metadata")
        XCTAssertEqual(value.event.valueEventsUrl, "https://relay.example.org/v1/liveitems/\(id)/events")
    }

    func testOtherEventUsesSocketIo() throws {
        let value = try XCTUnwrap(LiveItemEvent.resolve(
            status: 200, body: document(reserved: false), documentURL: URL(string: documentURI)!, fallback: nil
        ))
        XCTAssertEqual(value.source, .socketIO)
        XCTAssertEqual(value.event.form, .eventQuery)
        XCTAssertEqual(value.event.socketIoPollingUrl, fallback.event.socketIoPollingUrl)
    }

    func testUnknownEventGivesNoLiveData() {
        let body = Data(#"{"error":"event_not_found"}"#.utf8)
        XCTAssertNil(LiveItemEvent.resolve(status: 404, body: body, documentURL: URL(string: documentURI)!, fallback: fallback))
    }

    func testOtherAnswerGivesTheFallback() {
        let url = URL(string: documentURI)!
        for (status, body) in [
            (404, Data(#"{"error":"not_found"}"#.utf8)), (500, Data()), (200, Data("<html>".utf8)),
            (200, document(reserved: true, version: 2))
        ] {
            XCTAssertEqual(LiveItemEvent.resolve(status: status, body: body, documentURL: url, fallback: fallback), fallback)
        }
    }

    func testFetchUsesTheURLAfterRedirectsAndATransportErrorGivesTheFallback() async {
        let redirected = URL(string: "https://relay.example.org/v1/liveitems/\(id)")!
        let read = await LiveItemEvent.resolve(
            document: URL(string: documentURI)!, fallback: fallback,
            fetcher: FakeDocuments(result: .success((200, document(reserved: true), redirected)))
        )
        XCTAssertEqual(read?.event.origin, "https://relay.example.org")
        let failed = await LiveItemEvent.resolve(
            document: URL(string: documentURI)!, fallback: fallback, fetcher: FakeDocuments(result: .failure(URLError(.timedOut)))
        )
        XCTAssertEqual(failed, fallback)
    }

    func testRowGivesTheLiveValuesAndFallsBackToTheFirstValue() throws {
        let json = #"""
        [{"feed_guid":"f","live_item_guid":"l","title":"T","status":"live","live_value_uri":"a","live_value_protocol":null,
          "live_values":[{"uri":"a","protocol":null},{"uri":"b","protocol":"musicindex"}]},
         {"feed_guid":"f","live_item_guid":"m","title":"T","status":"live","live_value_uri":"a","live_value_protocol":"socket.io"}]
        """#
        let rows = try JSONDecoder().decode([LiveItemRow].self, from: Data(json.utf8))
        XCTAssertEqual(rows[0].liveValueTags, [LiveValueTag(uri: "a", protocol: ""), LiveValueTag(uri: "b", protocol: "musicindex")])
        XCTAssertEqual(rows[1].liveValueTags, [LiveValueTag(uri: "a", protocol: "socket.io")])
    }
}

private struct FakeDocuments: DocumentFetching {
    let result: Result<(Int, Data, URL), URLError>

    func fetchDocument(_ url: URL) async throws -> (status: Int, body: Data, url: URL) {
        let value = try result.get()
        return (value.0, value.1, value.2)
    }
}
