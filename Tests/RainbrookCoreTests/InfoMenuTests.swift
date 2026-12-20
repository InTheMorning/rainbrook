import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class InfoMenuTests: XCTestCase {
    private let website = URL(string: "https://artist.example/about")!
    private let rss = URL(string: "https://artist.example/feed.xml")!
    private let live = URL(string: "https://artist.example/live")!
    private let stream = URL(string: "https://station.example/stream")!

    func testReleaseTrackAndLiveItemEntries() {
        for isLive in [false, true] {
            let item = InfoMenu.NowPlaying(title: "Track", feedGuid: "private-guid", websiteURL: website,
                                           npub: "npub123", rssURL: rss, livePageURL: isLive ? live : nil)
            let groups = InfoMenu.groups(nowPlaying: item, station: nil)
            XCTAssertEqual(groups.count, 1)
            XCTAssertEqual(groups.first?.title, "Now playing: Track")
            let entries = groups[0].entries
            XCTAssertEqual(entries.map(\.title), (isLive ? ["Open Live Page"] : []) +
                           ["Listing on musicindex.org", "Website: artist.example", "Nostr", "RSS feed", "Copy RSS URL"])
            XCTAssertEqual(entries.map(\.action), (isLive ? [.open(live)] : []) + [
                .open(URL(string: "https://musicindex.org/#feed=private-guid")!), .open(website),
                .open(URL(string: "https://njump.me/npub123")!), .open(rss), .copy(rss.absoluteString)
            ])
            XCTAssertFalse(entries.contains { $0.title.contains("private-guid") })
            XCTAssertTrue(InfoMenu.isActive(nowPlaying: item, station: nil))
        }
    }

    func testStationAndGroupSequence() {
        for hasWebsite in [false, true] {
            let station = InfoMenu.StationInfo(name: "Radio", websiteURL: hasWebsite ? website : nil, streamURL: stream)
            let groups = InfoMenu.groups(nowPlaying: .init(title: "Track", rssURL: rss), station: station)
            XCTAssertEqual(groups.map(\.title), ["Now playing: Track", "Station: Radio"])
            XCTAssertEqual(groups[1].entries.map(\.title), (hasWebsite ? ["Website: artist.example"] : []) +
                           ["Copy Stream URL", "Edit Station"])
            XCTAssertEqual(groups[1].entries.map(\.action), (hasWebsite ? [.open(website)] : []) +
                           [.copy(stream.absoluteString), .editStation])
            XCTAssertTrue(InfoMenu.isActive(nowPlaying: nil, station: station))
        }
    }

    func testMissingValuesGiveNoEntryOrEmptyGroup() {
        XCTAssertEqual(InfoMenu.groups(nowPlaying: nil, station: nil), [])
        XCTAssertFalse(InfoMenu.isActive(nowPlaying: nil, station: nil))
        let titleOnly = InfoMenu.NowPlaying(title: "Track")
        XCTAssertEqual(InfoMenu.groups(nowPlaying: titleOnly, station: nil), [])
        XCTAssertFalse(InfoMenu.isActive(nowPlaying: titleOnly, station: nil))
        let inputs: [(InfoMenu.NowPlaying, [String])] = [
            (.init(title: "Track", feedGuid: "f"), ["Listing on musicindex.org"]),
            (.init(title: "Track", websiteURL: website), ["Website: artist.example"]),
            (.init(title: "Track", npub: "npub123"), ["Nostr"]),
            (.init(title: "Track", rssURL: rss), ["RSS feed", "Copy RSS URL"]),
            (.init(title: "Track", livePageURL: live), ["Open Live Page"])
        ]
        for (item, titles) in inputs {
            XCTAssertEqual(InfoMenu.groups(nowPlaying: item, station: nil).first?.entries.map(\.title), titles)
        }
    }
    func testSongAndSupportLinksGiveAllFourGroupsInOrder() throws {
        let song = try XCTUnwrap(TrackActions.Song(feedGuid: "song-feed", itemGuid: "song-item", title: "Song", group: .music))
        let links = [
            RelaySupportLink(url: website.absoluteString, label: "Support artist", shownText: "Support artist"),
            RelaySupportLink(url: rss.absoluteString, label: nil, shownText: "artist.example")
        ]
        let groups = InfoMenu.groups(
            nowPlaying: .init(title: "Show", rssURL: rss),
            station: .init(name: "Radio", streamURL: stream), song: song, supportLinks: links
        )
        XCTAssertEqual(groups.map(\.title), ["Song: Song", "Now playing: Show", "Support links", "Station: Radio"])
        XCTAssertEqual(groups[0].entries.map(\.title), ["Open Release"])
        XCTAssertEqual(groups[0].entries.map(\.action), [.openRelease(.release(feedGuid: "song-feed", title: "Song"))])
        XCTAssertEqual(groups[2].entries.map(\.title), ["Support artist", "artist.example"])
        XCTAssertEqual(groups[2].entries.map(\.action), [.open(website), .open(rss)])
    }

    func testSongOrSupportLinksAloneMakeMenuActive() throws {
        let song = try XCTUnwrap(TrackActions.Song(feedGuid: "f", itemGuid: "i", title: "Song", group: .music))
        XCTAssertTrue(InfoMenu.isActive(nowPlaying: nil, station: nil, song: song))
        let links = [RelaySupportLink(url: website.absoluteString, label: nil, shownText: "artist.example")]
        XCTAssertTrue(InfoMenu.isActive(nowPlaying: nil, station: nil, supportLinks: links))
        XCTAssertEqual(InfoMenu.groups(nowPlaying: nil, station: nil, song: song).map(\.title), ["Song: Song"])
        XCTAssertEqual(InfoMenu.groups(nowPlaying: nil, station: nil, supportLinks: []).map(\.title), [])
    }

}
