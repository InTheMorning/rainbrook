import Foundation
import MusicIndexFFI
import RainbrookCore
import XCTest

/// ADR 0058 items 39, 40 and 46: the title with no track.
final class StationLinesTests: XCTestCase {
    private let track = TrackLines(title: "Song", artist: "Artist", artwork: nil, album: nil, date: nil)

    func testAStationWithNoTrackShowsItsName() {
        let lines = StationLines(liveItem: nil, stationName: "Radio Test")
            .select(track: nil, identity: nil, valueEnded: false)
        XCTAssertEqual(lines, titleOnly("Radio Test"))
        XCTAssertEqual(trackLinesNowPlayingArtist(lines: lines, language: "en"), "Live radio")
    }

    func testTheIdentityTitleWinsOverTheStationName() {
        let identity = StationIdentity(title: "Identity", image: nil)
        XCTAssertEqual(
            StationLines(liveItem: nil, stationName: "Radio Test")
                .select(track: nil, identity: identity, valueEnded: false),
            titleOnly("Identity")
        )
    }

    func testAnEndedValueWithNoIdentityTitleShowsTheStationName() {
        let identity = StationIdentity(title: nil, image: "https://example.com/station.png")
        XCTAssertEqual(
            StationLines(liveItem: nil, stationName: "Radio Test")
                .select(track: track, identity: identity, valueEnded: true),
            titleOnly("Radio Test")
        )
    }

    /// The session keeps no name, so the next view uses the new name.
    func testANewStationNameAppliesWhileTheSessionContinues() throws {
        let session = DisplaySession(event: try parseRelayEvent(uri: "https://api.musicindex.org/v1/liveitems/DFnUwDM1mzcljaF4pI9Q6w"))
        _ = session.update(event: .icyText(value: IcyText(text: "", titleAlone: nil, segmentFrame: nil)))
        XCTAssertEqual(lines(session, stationName: "Old Name"), titleOnly("Old Name"))
        XCTAssertEqual(lines(session, stationName: "New Name"), titleOnly("New Name"))
    }

    func testOnlyAStationWithNoNameShowsRainbrook() {
        XCTAssertEqual(StationLines(liveItem: nil, stationName: nil).fallbackTitle, "Rainbrook")
        XCTAssertEqual(StationLines(liveItem: nil, stationName: "").fallbackTitle, "Rainbrook")
    }

    private func lines(_ session: DisplaySession, stationName: String) -> TrackLines {
        let names = StationLines(liveItem: nil, stationName: stationName)
        let view = session.view(fallbackTitle: names.fallbackTitle)
        return names.select(track: view.lines, identity: nil, valueEnded: view.valueEnded)
    }

    private func titleOnly(_ title: String) -> TrackLines {
        TrackLines(title: title, artist: nil, artwork: nil, album: nil, date: nil)
    }
}
