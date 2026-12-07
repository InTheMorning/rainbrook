import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0036 §The value of an on-demand item: the map from a musicindex track to the play of the crate.
/// The case files of musicindex-relay-client test the payload. This test checks only the field map of the app.
final class TrackValuePlayTests: XCTestCase {
    private func track(_ json: String) throws -> TrackResponse {
        try JSONDecoder().decode(TrackResponse.self, from: Data(json.utf8))
    }

    func testFixtureTrackGivesEachFieldOfThePlay() throws {
        let url = try XCTUnwrap(Bundle.module.url(
            forResource: "track-payment-routes", withExtension: "json", subdirectory: "Vectors/musicindex"
        ))
        let track = try JSONDecoder().decode(MusicIndexObject<TrackResponse>.self, from: Data(contentsOf: url)).data
        let id = UUID()
        let play = track.valuePlay(playID: id)
        XCTAssertEqual(play.title, "my love, my love, my love")
        XCTAssertEqual(play.feedGuid, "820f8fda-3e71-5aa8-b7bd-38cfac698db4")
        XCTAssertEqual(play.itemGuid, "4d0573e4-89a3-4dcc-b0c8-7265355ace37")
        XCTAssertEqual(play.feedTitle, "my love, my love, my love")
        XCTAssertEqual(play.playId, id.uuidString)
        XCTAssertEqual(play.destinations, [RelayValueDestination(
            kind: .node(pubkey: "02682b7c86f474d082fa9d274c3751291225448468691784c6f112187de975a8c2"),
            name: "shy kids via Wavlake", split: 100, fee: false,
            customKey: "16180339", customValue: "4d0573e4-89a3-4dcc-b0c8-7265355ace37"
        )])
    }

    func testRouteFieldsGoToTheDestinationAndAnInvalidRouteIsRemoved() throws {
        let track = try track(#"""
        {"track_guid":"t","feed_guid":"f","title":"Title","payment_routes":[
          {"route_type":"node","address":"bad","split":100},
          {"recipient_name":"First","route_type":"lnaddress","address":"A@Merchant.io","split":25,"fee":true,
           "custom_key":"1","custom_value":"v"},
          {"recipient_name":"Second","route_type":"lnaddress","address":"b@merchant.io","split":75}
        ]}
        """#)
        let play = track.valuePlay(playID: UUID())
        XCTAssertNil(play.feedTitle)
        XCTAssertEqual(play.destinations, [
            RelayValueDestination(
                kind: .lightningAddress(name: "a", host: "merchant.io"), name: "First", split: 25, fee: true,
                customKey: "1", customValue: "v"
            ),
            RelayValueDestination(
                kind: .lightningAddress(name: "b", host: "merchant.io"), name: "Second", split: 75, fee: false,
                customKey: nil, customValue: nil
            )
        ])
    }

    func testTrackWithNoRoutesGivesNoDestination() throws {
        let track = try track(#"{"track_guid":"t","feed_guid":"f","title":"Title"}"#)
        XCTAssertEqual(track.valuePlay(playID: UUID()).destinations, [])
    }
}
