import Foundation
import Testing
@testable import RainbrookCore

/// ADR 0020 §Stream quality: a false length of icecast-kh stopped the ICY titles on 2026-12-25.
@Suite struct IcecastRangeTests {
    private func playbackURL(_ text: String, status: Int = 206, range: String? = "bytes 0-1/1073741823") throws -> String {
        let url = try #require(URL(string: text))
        return IcecastRange.playbackURL(url, status: status, contentRange: range).absoluteString
    }

    @Test func aFalseLengthAddsTheQueryItem() throws {
        #expect(try playbackURL("https://radio.example/listen/a/radio.mp3")
            == "https://radio.example/listen/a/radio.mp3?_hdr=36")
    }

    @Test func theQueryOfTheStationStaysAsItIs() throws {
        #expect(try playbackURL("https://radio.example/a?sig=a%2Bb%3D&x=1")
            == "https://radio.example/a?sig=a%2Bb%3D&x=1&_hdr=36")
        #expect(try playbackURL("https://radio.example/a?") == "https://radio.example/a?_hdr=36")
        #expect(try playbackURL("https://radio.example/a?_hdr=4") == "https://radio.example/a?_hdr=4")
    }

    @Test func eachOtherAnswerKeepsTheURL() throws {
        let url = "https://radio.example/a.mp3"
        #expect(try playbackURL(url, status: 200, range: nil) == url)
        #expect(try playbackURL(url, range: nil) == url)
        #expect(try playbackURL(url, range: "bytes 0-1/5242880") == url)
        #expect(try playbackURL(url, range: "bytes 0-1/*") == url)
    }
}
