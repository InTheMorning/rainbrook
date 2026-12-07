import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class TrackLinesTests: XCTestCase {
    // MARK: - select with relay and ICY

    func testSelectGivesRelayTrackWhenBothRelayAndICYArePresent() {
        let relay = RelayTrackDisplay.fixture(
            artist: "Relay Artist",
            title: "Relay Title",
            artwork: .url(url: "https://example.com/art.jpg")
        )
        let icy = IcyTrack(artist: "ICY Artist", title: "ICY Title")

        let result = TrackLines.select(relay: relay, icy: icy)

        XCTAssertEqual(result.title, "Relay Title")
        XCTAssertEqual(result.artist, "Relay Artist")
        XCTAssertNotNil(result.artwork)
    }

    // MARK: - select with only ICY

    func testSelectGivesICYTitleAndArtistWithNoArtworkWhenOnlyICYIsPresent() {
        let icy = IcyTrack(artist: "ICY Artist", title: "ICY Title")

        let result = TrackLines.select(relay: nil, icy: icy)

        XCTAssertEqual(result.title, "ICY Title")
        XCTAssertEqual(result.artist, "ICY Artist")
        XCTAssertNil(result.artwork)
    }

    // MARK: - select with neither

    func testSelectGivesDefaultWhenNeitherRelayNorICYArePresent() {
        let result = TrackLines.select(relay: nil, icy: nil)

        XCTAssertEqual(result.title, TrackLines.defaultTitle)
        XCTAssertNil(result.artist)
        XCTAssertNil(result.artwork)
    }

    // MARK: - empty relay title

    func testEmptyRelayTitleGivesDefaultTitle() {
        let relay = RelayTrackDisplay.fixture(artist: "Relay Artist", title: "", artwork: nil)

        let result = TrackLines.select(relay: relay, icy: nil)

        XCTAssertEqual(result.title, TrackLines.defaultTitle)
    }

    // MARK: - empty relay artist

    func testEmptyRelayArtistGivesNil() {
        let relay = RelayTrackDisplay.fixture(artist: "", title: "Relay Title", artwork: nil)

        let result = TrackLines.select(relay: relay, icy: nil)

        XCTAssertNil(result.artist)
    }

    // MARK: - nowPlayingArtist

    func testNowPlayingArtistGivesTheArtist() {
        let lines = TrackLines(title: "Title", artist: "Artist", artwork: nil)

        XCTAssertEqual(lines.nowPlayingArtist, "Artist")
    }

    func testNowPlayingArtistGivesDefaultWhenArtistIsNil() {
        let lines = TrackLines(title: "Title", artist: nil, artwork: nil)

        XCTAssertEqual(lines.nowPlayingArtist, TrackLines.defaultNowPlayingArtist)
    }

    // MARK: - album (ADR 0019)

    func testSelectCopiesAlbumFromRelayTrack() {
        let relay = RelayTrackDisplay.fixture(
            artist: "Relay Artist",
            title: "Relay Title",
            artwork: nil,
            album: "Way to Go"
        )

        let result = TrackLines.select(relay: relay, icy: nil)

        XCTAssertEqual(result.album, "Way to Go")
    }

    func testSelectGivesNilAlbumForICYTrack() {
        let icy = IcyTrack(artist: "ICY Artist", title: "ICY Title")

        let result = TrackLines.select(relay: nil, icy: icy)

        XCTAssertNil(result.album)
    }

    // MARK: - ADR 0031: the date line

    func testSelectGivesTheDateTextOfTheRelayTrack() {
        let relay = RelayTrackDisplay.fixture(
            artist: "A", title: "T", artwork: nil, pubDate: RelayPublicationDay(year: 2026, month: 11, day: 12)
        )

        let result = TrackLines.select(relay: relay, icy: nil)

        XCTAssertEqual(result.dateText(locale: Locale(identifier: "en_US")), "Nov 12, 2026")
        XCTAssertEqual(
            result.dateAccessibilityLabel(locale: Locale(identifier: "en_US")), "Publication date, Nov 12, 2026"
        )
    }

    func testTrackWithNoDateGivesNoDateText() {
        let result = TrackLines.select(relay: RelayTrackDisplay.fixture(artist: "A", title: "T", artwork: nil), icy: nil)

        XCTAssertNil(result.dateText())
        XCTAssertNil(result.dateAccessibilityLabel())
    }

    func testICYTrackHasNoDate() {
        let result = TrackLines.select(relay: nil, icy: IcyTrack(artist: "A", title: "T"))

        XCTAssertNil(result.date)
    }

    // MARK: - ADR 0031 rule 7: the date format

    func testDateFormatGivesTheSameDayInEachTimeZone() throws {
        let day = RelayPublicationDay(year: 2026, month: 11, day: 12)
        let saved = NSTimeZone.default
        defer { NSTimeZone.default = saved }
        for zone in ["Pacific/Kiritimati", "Pacific/Pago_Pago"] {
            NSTimeZone.default = try XCTUnwrap(TimeZone(identifier: zone))
            XCTAssertEqual(day.shownText(locale: Locale(identifier: "en_US")), "Nov 12, 2026", zone)
        }
    }
}
