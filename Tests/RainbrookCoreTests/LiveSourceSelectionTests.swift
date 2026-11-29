import Foundation
import XCTest
@testable import RainbrookCore

final class LiveSourceSelectionTests: XCTestCase {
    func testSelectsByJSONBody() {
        XCTAssertEqual(LiveSourceSelection.decide(status: 200, body: Data(#"{"seq":1,"track":null}"#.utf8)), .relay)
        XCTAssertEqual(LiveSourceSelection.decide(status: 404, body: Data(#"{"error":"event_not_found"}"#.utf8)), .relay)
        XCTAssertEqual(LiveSourceSelection.decide(status: 404, body: Data("<!DOCTYPE html>Cannot GET".utf8)), .socketIO)
        XCTAssertEqual(LiveSourceSelection.decide(status: nil, body: nil), .relay)
    }
}
