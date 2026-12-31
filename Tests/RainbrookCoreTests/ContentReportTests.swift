import Foundation
import MusicIndexFFI
import RainbrookCore
import XCTest

final class ContentReportTests: XCTestCase {
    func testMailURLRoundTrip() throws {
        let title = "Rock & roll + jazz? # café"
        let message = ReportMessage(subject: title, text: "\(title)\n\nReason:\n")
        let url = try XCTUnwrap(reportMailURL(address: AboutLinks.reportAddress, message: message))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        XCTAssertEqual(components.scheme, "mailto")
        XCTAssertEqual(components.path, AboutLinks.reportAddress)
        XCTAssertEqual(components.queryItems, [
            URLQueryItem(name: "subject", value: title),
            URLQueryItem(name: "body", value: "\(title)\r\n\r\nReason:\r\n")
        ])
        XCTAssertEqual(
            components.percentEncodedQuery,
            "subject=Rock%20%26%20roll%20%2B%20jazz%3F%20%23%20caf%C3%A9&body=Rock%20%26%20roll%20%2B%20jazz%3F%20%23%20caf%C3%A9%0D%0A%0D%0AReason%3A%0D%0A"
        )
    }

    func testMessagesIncludeAvailableGUIDs() throws {
        let track = try XCTUnwrap(ReportSubject.track(group: .music, title: "Song", feedGuid: "feed", trackGuid: "track"))
        let release = try XCTUnwrap(ReportSubject.feed(group: .music, title: "Album", feedGuid: "feed"))
        let trackMessage = try XCTUnwrap(reportMessage(subject: track, appVersion: "1.2.3", language: "en"))
        let releaseMessage = try XCTUnwrap(reportMessage(subject: release, appVersion: "1.2.3", language: "en"))
        XCTAssertEqual(trackMessage.text, "Track: Song\nFeed GUID: feed\nTrack GUID: track\nApp version: 1.2.3\n\nReason:\n")
        XCTAssertEqual(releaseMessage.text, "Release: Album\nFeed GUID: feed\nApp version: 1.2.3\n\nReason:\n")
    }

    func testLocalAndCuratorItemsHaveNoSubject() {
        for route in [
            BrowserRoute.privateRelease(feedGuid: "private:feed", title: "Private"),
            .podcast(target: .show(feedGuid: "private:feed", title: "Private")),
            .curator(feedGuid: "curator", name: "Curator"),
            .personalPlaylist(id: "local", name: "Playlist")
        ] {
            XCTAssertNil(ReportSubject.page(route: route, title: "Title"))
        }
        XCTAssertNil(ReportSubject.track(group: .podcast, title: "Episode", feedGuid: "feed", trackGuid: "private:track"))
        XCTAssertNil(ReportSubject.track(group: .podcast, title: "Episode", feedGuid: "feed", trackGuid: "track", isPrivate: true))
        XCTAssertNil(ReportSubject.station(StationRow(
            id: "local", kind: .typed, name: "Station", imageUrl: nil, state: .offAir, candidates: [],
            versions: [], liveValues: [], stream: nil, alternateStream: nil, trackInfo: nil,
            canPlay: false, showsLiveDot: false
        )))
    }

    /// musicindex ADR 0164 R-EXPLICIT-6 item 1: a curator row of New is a playlist.
    func testCuratorRowOfNewReportsItsPlaylist() throws {
        let row = NewRow(
            isExplicit: false, id: "curator-row", kind: .curator, title: "Playlist", subtitle: "", imageUrl: nil,
            newCount: 1, foundAt: 0, accessibilityLabel: "Playlist",
            pageOpen: .open(kind: .publicPlaylist, feedGuid: "playlist", trackGuid: nil, group: .music), menu: []
        )
        let subject = try XCTUnwrap(row.reportSubject)
        XCTAssertEqual(subject.kind, .playlist)
        XCTAssertEqual(subject.feedGuid, "playlist")
        XCTAssertEqual(subject.title, "Playlist")
    }

    func testReportKinds() throws {
        for (route, kind) in [
            (BrowserRoute.release(feedGuid: "feed", title: "Release"), ReportKind.release),
            (.podcast(target: .show(feedGuid: "feed", title: "Show")), .podcast),
            (.artistPublisher(feedGuid: "artist", name: "Artist"), .artist),
            (.artistName(key: "by-name", name: "Artist"), .artist),
            (.playlist(feedGuid: "playlist", title: "Playlist"), .playlist),
            (.podcast(target: .episode(feedGuid: "feed", trackGuid: "episode", title: "Episode")), .episode)
        ] {
            XCTAssertEqual(ReportSubject.page(route: route, title: "Title")?.kind, kind)
        }
        let artist = try XCTUnwrap(ReportSubject.page(route: .artistName(key: "by-name", name: "Artist"), title: "Artist"))
        XCTAssertNil(artist.feedGuid)
        XCTAssertEqual(artist.title, "Artist")
        XCTAssertEqual(ReportSubject.track(group: .music, title: "Song", feedGuid: "feed", trackGuid: "song")?.kind, .track)
        XCTAssertEqual(ReportSubject.track(group: .podcast, title: "Episode", feedGuid: "feed", trackGuid: "episode")?.kind, .episode)

        var station = StationRow(
            id: "saved", kind: .feed(group: .music, feedGuid: "feed"), name: "Live Show", imageUrl: nil,
            state: .ready(liveItemGuid: "live", status: "live"), candidates: [], versions: [], liveValues: [],
            stream: nil, alternateStream: nil, trackInfo: nil, canPlay: true, showsLiveDot: true
        )
        station.liveItemGuid = "live"
        let live = try XCTUnwrap(ReportSubject.station(station))
        XCTAssertEqual(live.kind, .liveItem)
        XCTAssertEqual(live.feedGuid, "feed")
        XCTAssertEqual(live.trackGuid, "live")
        // A read or a failure keeps the live item of the row.
        for state in [StationState.loading, .failed(text: "No answer", failure: .transport)] {
            station.state = state
            XCTAssertEqual(ReportSubject.station(station)?.trackGuid, "live")
        }
        station.state = .offAir
        station.liveItemGuid = nil
        XCTAssertEqual(ReportSubject.station(station)?.feedGuid, "feed")
        XCTAssertNil(ReportSubject.station(station)?.trackGuid)
    }
}
