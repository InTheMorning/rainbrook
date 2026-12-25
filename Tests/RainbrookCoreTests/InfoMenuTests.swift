import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0058 items 49 to 51. The crate cases check the groups (musicindex-lib api task 059). These tests check the
/// input that the player gives to `infoMenuState`.
final class InfoMenuTests: XCTestCase {
    private func station(kind: StationKind, sources: [String]) -> StationRow {
        StationRow(id: "s", kind: kind, name: "Radio", imageUrl: nil, state: .unread,
                   candidates: sources.isEmpty ? [] : [MediaCandidate(kind: .enclosure, mimeType: nil, sources: sources)],
                   versions: [], liveValues: [], stream: nil, alternateStream: nil, trackInfo: nil,
                   canPlay: true, showsLiveDot: false)
    }

    func testThePlayerGivesTheStationNameKindAndSelectedStream() {
        let stream = "https://station.example/stream"
        let alternate = "https://station.example/other"
        var row = station(kind: .typed, sources: [])
        row.stream = stream
        row.alternateStream = alternate
        row.candidates = [
            MediaCandidate(kind: .alternate, mimeType: nil, sources: [alternate]),
            MediaCandidate(kind: .enclosure, mimeType: nil, sources: [stream])
        ]
        let input = InfoMenuInput.player(song: nil, trackTitle: "Track", feedGuid: nil, feed: nil, supportLinks: [],
                                         station: row)
        XCTAssertEqual(input.station, InfoMenuStation(name: "Radio", kind: .typed, streamUrl: alternate))
        let state = infoMenuState(input: input, language: "en")
        XCTAssertEqual(state.groups.map(\.title), ["Station: Radio"])
        XCTAssertEqual(state.groups.first?.entries.map(\.action),
                       [.copyText(text: alternate), .editStation])
        XCTAssertTrue(state.active)

        let noSource = InfoMenuInput.player(song: nil, trackTitle: "Track", feedGuid: nil, feed: nil, supportLinks: [],
                                            station: station(kind: .typed, sources: []))
        XCTAssertNil(noSource.station?.streamUrl)
        XCTAssertFalse(infoMenuState(input: noSource, language: "en").active)
        let feedStation = InfoMenuInput.player(song: nil, trackTitle: "Track", feedGuid: nil, feed: nil, supportLinks: [],
                                               station: station(kind: .feed(group: .music, feedGuid: "f"),
                                                                sources: ["https://station.example/stream"]))
        XCTAssertEqual(infoMenuState(input: feedStation, language: "en").groups, [])
    }

    func testThePlayerGivesTheFeedGuidOfALocalKeyAndTheCrateGivesNoListingRow() {
        let feed = PlayFeed(title: "Feed", websiteUrl: "https://artist.example/about", npub: nil, feedUrl: nil)
        let input = InfoMenuInput.player(song: nil, trackTitle: "Track", feedGuid: "private:feed", feed: feed,
                                         supportLinks: [], station: nil)
        XCTAssertEqual(input.feedGuid, "private:feed")
        XCTAssertEqual(infoMenuState(input: input, language: "en").groups.first?.entries.map(\.label), ["Website: artist.example"])

        let listed = InfoMenuInput.player(song: nil, trackTitle: "Track", feedGuid: "feed", feed: nil, supportLinks: [],
                                          station: nil)
        XCTAssertEqual(infoMenuState(input: listed, language: "en").groups.first?.entries.map(\.action),
                       [.openUrl(url: "https://musicindex.org/#feed=feed")])
    }

    func testPodcastListingHasTheGroup() {
        let input = InfoMenuInput.player(song: nil, trackTitle: "Episode", feedGuid: "show", feed: nil,
                                         group: .podcast, supportLinks: [], station: nil)
        XCTAssertEqual(infoMenuState(input: input, language: "en").groups.first?.entries.map(\.action),
                       [.openUrl(url: "https://musicindex.org/#feed=show&group=podcast")])
    }

    func testTheSongOfAQueueItemOpensItsPageAndTheSupportLinksFollow() throws {
        let item = QueueItem(group: .podcast, feedGuid: "s1", trackGuid: "e1", title: "Episode",
                             audioURL: URL(string: "https://example.org/e1.mp3")!)
        let song = trackSongSelect(queue: item, title: "Old title", payload: nil)
        let links = [RelaySupportLink(url: "https://artist.example/tip", label: "Tip", shownText: "Tip")]
        let state = infoMenuState(input: .player(song: song, trackTitle: "Episode", feedGuid: nil, feed: nil,
                                                 supportLinks: links, station: nil), language: "en")
        XCTAssertEqual(state.groups.map(\.title), ["Song: Episode", "Support links"])
        let open = try XCTUnwrap(state.groups.first?.entries.first?.action)
        XCTAssertEqual(open.browserRoute, .podcast(target: .show(feedGuid: "s1", title: "Episode")))
        XCTAssertNil(InfoMenuAction.editStation.browserRoute)
        XCTAssertEqual(state.groups.last?.entries.map(\.action), [.openUrl(url: "https://artist.example/tip")])
    }

    func testNoInputGivesNoGroupAndAnInactiveButton() {
        let state = infoMenuState(input: .player(song: nil, trackTitle: "Track", feedGuid: nil, feed: nil,
                                                 supportLinks: [], station: nil), language: "en")
        XCTAssertEqual(state.groups, [])
        XCTAssertFalse(state.active)
    }
}
