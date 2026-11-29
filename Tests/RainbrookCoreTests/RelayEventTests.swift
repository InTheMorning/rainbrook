import Foundation
import XCTest
@testable import RainbrookCore

final class RelayEventTests: XCTestCase {
    func testParsesFirstFormWithEventID() throws {
        let uri = "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w"
        let event = try RelayEvent(uri: uri)
        XCTAssertEqual(event.origin, URL(string: "https://api.musicindex.org")!)
        XCTAssertEqual(event.eventID, "DFnUwDM1mzcljaF4pI9Q6w")
        XCTAssertEqual(event.form, .liveItems)
    }

    func testParsesFirstFormWithTrailingSlash() throws {
        let uri = "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w/"
        let event = try RelayEvent(uri: uri)
        XCTAssertEqual(event.origin, URL(string: "https://api.musicindex.org")!)
        XCTAssertEqual(event.eventID, "DFnUwDM1mzcljaF4pI9Q6w")
        XCTAssertEqual(event.form, .liveItems)
    }

    func testParsesSecondFormWithQueryParameter() throws {
        let uri = "https://curiohoster.com/event?event_id=1873a383-d918-44e1-b6ff-c3598189dab6"
        let event = try RelayEvent(uri: uri)
        XCTAssertEqual(event.origin, URL(string: "https://curiohoster.com")!)
        XCTAssertEqual(event.eventID, "1873a383-d918-44e1-b6ff-c3598189dab6")
        XCTAssertEqual(event.form, .eventQuery)
        XCTAssertEqual(
            event.socketIOPollingURL,
            URL(string: "https://curiohoster.com/socket.io/?EIO=4&transport=polling&event_id=1873a383-d918-44e1-b6ff-c3598189dab6")
        )
    }

    func testKeepsPort() throws {
        let uri = "https://relay.example.com:8443/v1/liveitems/abc"
        let event = try RelayEvent(uri: uri)
        XCTAssertEqual(event.origin, URL(string: "https://relay.example.com:8443")!)
        XCTAssertEqual(event.eventID, "abc")
    }

    func testRejectsHttpScheme() {
        let uri = "http://api.musicindex.org/v1/liveitems/abc"
        XCTAssertThrowsError(try RelayEvent(uri: uri)) { error in
            XCTAssertEqual(error as? RelayEvent.ParseError, .scheme)
            let message = (error as? RelayEvent.ParseError)?.errorDescription ?? ""
            XCTAssertEqual(message, "The live value address must start with https.")
        }
    }

    func testRejectsWrongPath() {
        let uri = "https://api.musicindex.org/other/abc"
        XCTAssertThrowsError(try RelayEvent(uri: uri)) { error in
            XCTAssertEqual(error as? RelayEvent.ParseError, .path)
        }
    }

    func testRejectsEventPathWithoutQueryParam() {
        let uri = "https://api.musicindex.org/event"
        XCTAssertThrowsError(try RelayEvent(uri: uri)) { error in
            XCTAssertEqual(error as? RelayEvent.ParseError, .path)
        }
    }

    func testRejectsInvalidEventIDWithSlash() {
        let uri = "https://api.musicindex.org/v1/liveitems/abc/def"
        XCTAssertThrowsError(try RelayEvent(uri: uri)) { error in
            XCTAssertEqual(error as? RelayEvent.ParseError, .eventID)
        }
    }

    func testRejectsInvalidEventIDWithSpace() {
        let uri = "https://api.musicindex.org/v1/liveitems/abc def"
        XCTAssertThrowsError(try RelayEvent(uri: uri)) { error in
            XCTAssertEqual(error as? RelayEvent.ParseError, .eventID)
        }
    }

    func testDisplayURL() throws {
        let uri = "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w"
        let event = try RelayEvent(uri: uri)
        let expected = URL(string: "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w/display")!
        XCTAssertEqual(event.displayURL, expected)
    }

    func testDisplayEventsURL() throws {
        let uri = "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w"
        let event = try RelayEvent(uri: uri)
        let expected = URL(string: "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w/display/events")!
        XCTAssertEqual(event.displayEventsURL, expected)
    }

    func testArtworkURL() throws {
        let uri = "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w"
        let event = try RelayEvent(uri: uri)
        let sha256 = "a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2"
        let expected = URL(string: "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w/artwork/\(sha256)")!
        XCTAssertEqual(event.artworkURL(sha256: sha256), expected)
    }

    func testTrimsWhitespace() throws {
        let uri = "  https://api.musicindex.org/v1/liveitems/abc  \n"
        let event = try RelayEvent(uri: uri)
        XCTAssertEqual(event.eventID, "abc")
    }

    func testMissingHostThrowsPath() {
        XCTAssertThrowsError(try RelayEvent(uri: "https:///v1/liveitems/abc")) { error in
            XCTAssertEqual(error as? RelayEvent.ParseError, .path)
        }
    }

    func testMetadataURL() throws {
        let uri = "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w"
        let event = try RelayEvent(uri: uri)
        let expected = URL(
            string: "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w/metadata"
        )!
        XCTAssertEqual(event.metadataURL, expected)
    }

    func testValueEventsURL() throws {
        let uri = "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w"
        let event = try RelayEvent(uri: uri)
        let expected = URL(
            string: "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w/events"
        )!
        XCTAssertEqual(event.valueEventsURL, expected)
    }
}
