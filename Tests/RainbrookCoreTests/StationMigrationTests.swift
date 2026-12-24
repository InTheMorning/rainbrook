import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class StationMigrationTests: XCTestCase {
    func testStoredIPhoneStationsReadWithoutLoss() throws {
        let url = try XCTUnwrap(Bundle.module.url(
            forResource: "iphone-stations", withExtension: "json", subdirectory: "Vectors/stations"))
        let vector = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: url))
        let json = try XCTUnwrap(vector["json"])
        let selected = try XCTUnwrap(vector["selected"])
        XCTAssertTrue(json.contains("\\/"))
        let list = try MusicIndexFFI.StationList.read(
            baseUrl: "https://api.example.org", json: json, selected: selected, language: "en")
        let view = list.view(language: "en")
        XCTAssertEqual(view.selected, selected)
        XCTAssertEqual(view.rows.map(\.id), [
            "11111111-1111-4111-8111-111111111111",
            "22222222-2222-4222-8222-222222222222",
            "33333333-3333-4333-8333-333333333333"
        ])
        XCTAssertEqual(view.rows.map(\.name), [
            "First Station", "second.example.org", String(repeating: "a", count: 39) + "🎵"
        ])
        XCTAssertEqual(view.rows.map { $0.candidates.map { $0.sources } }, [
            [["https://radio.example.org/live/stream"], ["https://radio.example.org/alternate"]],
            [["http://second.example.org/stream"]],
            [["https://third.example.org:8443/live"]]
        ])
        XCTAssertEqual(view.rows.map(\.trackInfo), ["https://relay.example.org/event?event_id=first", nil, nil])
        XCTAssertEqual(view.rows.map(\.kind), [.typed, .typed, .typed])
    }
}
