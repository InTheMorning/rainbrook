import Foundation
import XCTest
@testable import RainbrookCore

final class OnDemandValueTests: XCTestCase {
    // ADR 0036 §The value of an on-demand item items 1, 4 and 5.
    func testFixturePayloadKeepsPaymentFieldsAndPlayIdentity() throws {
        let url = Bundle.module.url(forResource: "track-payment-routes", withExtension: "json", subdirectory: "Vectors/musicindex")!
        let track = try JSONDecoder().decode(MusicIndexObject<TrackResponse>.self, from: Data(contentsOf: url)).data
        let id = UUID()
        let payload = try XCTUnwrap(LiveValuePayload.onDemand(track: track, playID: id))
        XCTAssertEqual(payload.title, track.title)
        XCTAssertEqual(payload.eventGuid, id.uuidString)
        XCTAssertEqual(payload.blockGuid, "play:" + id.uuidString)
        XCTAssertEqual(payload.feedGuid, track.feedGuid)
        XCTAssertEqual(payload.itemGuid, track.trackGuid)
        XCTAssertEqual(payload.podcastName, track.feedTitle)
        XCTAssertNil(payload.image)
        XCTAssertEqual(payload.destinations, [LiveValueDestination(
            kind: .node(pubkey: "02682b7c86f474d082fa9d274c3751291225448468691784c6f112187de975a8c2"),
            name: "shy kids via Wavlake", split: 100, fee: false,
            customKey: "16180339", customValue: track.trackGuid
        )])
    }

    // ADR 0036 §Payable destinations and §The value of an on-demand item item 4.
    func testInvalidRoutesAreFilteredAndValidRoutesKeepOrder() throws {
        let invalid = [
            #"{"route_type":"lnaddress","address":"a@example.invalid","split":100}"#,
            #"{"route_type":"node","address":"bad","split":100}"#
        ] + ["true", "false", "null", "\"100\"", "{}", "[]", "0", "-1"].map {
            #"{"route_type":"lnaddress","address":"a@merchant.io","split":\#($0)}"#
        } + [#"{"route_type":"lnaddress","address":"a@merchant.io"}"#]
        for route in invalid {
            XCTAssertNil(LiveValuePayload.onDemand(track: try decodeTrack(routes: [route]), playID: UUID()))
        }
        XCTAssertNil(LiveValuePayload.onDemand(track: try decodeTrack(routes: []), playID: UUID()))
        let valid = [
            #"{"recipient_name":"First","route_type":"lnaddress","address":"A@Merchant.io","split":25,"fee":true,"custom_key":"1","custom_value":"v"}"#,
            #"{"recipient_name":"Second","route_type":"lnaddress","address":"b@merchant.io","split":75}"#
        ]
        let payload = try XCTUnwrap(LiveValuePayload.onDemand(track: try decodeTrack(routes: invalid + valid), playID: UUID()))
        XCTAssertEqual(payload.destinations.map(\.name), ["First", "Second"])
        XCTAssertEqual(payload.destinations[0], LiveValueDestination(
            kind: .lightningAddress(name: "a", host: "merchant.io"), name: "First", split: 25,
            fee: true, customKey: "1", customValue: "v"
        ))
        XCTAssertNil(payload.podcastName)
    }

    // ADR 0036 §Payable destinations: relay decoding keeps the earlier field rules.
    func testRelayDestinationFieldsStayTheSame() throws {
        let text = #"{"title":"Song","eventGuid":"e","blockGuid":"b","value":{"destinations":[{"type":"lnaddress","address":"Artist@Merchant.io","name":"Artist","split":"25","fee":true,"customKey":"1","customValue":"v"},{"type":"node","address":"\#(String(repeating: "AB", count: 33))","split":75,"fee":1}]}}"#
        let payload = try XCTUnwrap(LiveValuePayload.decode(Data(text.utf8)))
        XCTAssertEqual(payload.destinations, [
            LiveValueDestination(kind: .lightningAddress(name: "artist", host: "merchant.io"), name: "Artist", split: 25, fee: true, customKey: "1", customValue: "v"),
            LiveValueDestination(kind: .node(pubkey: String(repeating: "ab", count: 33)), name: nil, split: 75, fee: false, customKey: nil, customValue: nil)
        ])
    }

    private func decodeTrack(routes: [String]) throws -> TrackResponse {
        let text = #"{"track_guid":"t","feed_guid":"f","title":"Song","feed_title":"","payment_routes":[\#(routes.joined(separator: ","))]}"#
        return try JSONDecoder().decode(TrackResponse.self, from: Data(text.utf8))
    }
}
