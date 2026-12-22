import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0035 §The sources. The crate cases test the commands of each source. These tests examine the values that the
/// app gives to the crate and the two side buttons.
final class TransportControlsTests: XCTestCase {
    private func item(_ group: MediumGroup, feed: String = "feed") throws -> QueueItem {
        QueueItem(group: group, feedGuid: feed, trackGuid: "item", title: "Item",
                  audioURL: try XCTUnwrap(URL(string: "https://example.org/a.mp3")))
    }

    private func track(feed: String, medium: String?) -> LibraryTrack {
        var track = LibraryTrack(group: .music, feedGuid: feed, trackGuid: "item", title: "Item", artist: "",
                                 releaseTitle: "Release", typeWord: "Album",
                                 audioURL: URL(string: "https://example.org/a.mp3")!)
        track.medium = medium
        return track
    }

    func testAQueueItemGivesTheControlsOfATrackOrAnEpisode() throws {
        XCTAssertEqual(TransportSource.onDemand(try item(.music), library: []), .track)
        XCTAssertEqual(TransportSource.onDemand(try item(.podcast), library: []), .episode)
        let privateItem = try item(.music, feed: "private:1")
        XCTAssertEqual(TransportSource.onDemand(privateItem, library: [track(feed: "private:1", medium: "music")]), .track)
        XCTAssertEqual(TransportSource.onDemand(privateItem, library: [track(feed: "private:1", medium: "podcast")]),
                       .episode)
        XCTAssertEqual(TransportSource.onDemand(privateItem, library: [track(feed: "private:2", medium: "music")]),
                       .episode, "ADR 0045: the key of a private item has its feed and its item.")
    }

    func testSideControlsOfEachSource() {
        XCTAssertEqual(TransportSource.track.leadingControl(hasWindow: false), .previous)
        XCTAssertEqual(TransportSource.track.trailingControl(showsGoLive: false), .next)
        XCTAssertEqual(TransportSource.episode.leadingControl(hasWindow: false), .back)
        XCTAssertEqual(TransportSource.episode.trailingControl(showsGoLive: false), .forward)
        XCTAssertEqual(TransportSource.hlsStation.leadingControl(hasWindow: true), .back)
        XCTAssertNil(TransportSource.hlsStation.leadingControl(hasWindow: false))
        XCTAssertEqual(TransportSource.hlsStation.trailingControl(showsGoLive: true), .goLive)
        XCTAssertNil(TransportSource.hlsStation.trailingControl(showsGoLive: false))
        XCTAssertNil(TransportSource.icecastStation.leadingControl(hasWindow: true))
        XCTAssertNil(TransportSource.icecastStation.trailingControl(showsGoLive: true))
    }

    /// The symbols and the labels hold the intervals of the crate.
    func testSkipIntervals() {
        XCTAssertEqual(skipBackwardSeconds(), 15)
        XCTAssertEqual(skipForwardSeconds(), 30)
    }

    func testOnlyAQueueItemIsOnDemand() {
        XCTAssertTrue([TransportSource.track, .episode, .episodeWithSongs].allSatisfy(\.isOnDemand))
        XCTAssertFalse([TransportSource.icecastStation, .hlsStation].contains(where: \.isOnDemand))
    }
}
