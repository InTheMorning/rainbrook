import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// ADR 0034 §Add more from the album or the artist.
final class QueueMoreTests: XCTestCase {
    private func item(_ feed: String, _ track: String, artist: String? = "Artist", group: MediumGroup = .music) -> QueueItem {
        QueueItem(group: group, feedGuid: feed, trackGuid: track, title: track, artist: artist,
                  imageAddress: nil, audioURL: URL(string: "https://example.com/\(track).mp3")!, candidates: [],
                  versions: [], durationSeconds: nil, isExplicit: false)
    }

    private func release(_ feed: String, artist: String = "Artist", tracks: [String]) -> LibraryRelease {
        LibraryRelease(group: .music, feedGuid: feed, title: "Title \(feed)", artist: artist, typeWord: "Album", tracks: tracks.map {
            LibraryTrack(group: .music, feedGuid: feed, trackGuid: $0, title: $0, artist: artist, releaseTitle: "Title \(feed)",
                         typeWord: "Album", audioURL: URL(string: "https://example.com/\($0).mp3")!)
        })
    }

    private func more(context: [QueueItem], queued: [String] = [], albumTitle: String? = nil, _ releases: [LibraryRelease]) -> QueueMore {
        let queue = MusicIndexFFI.PlaybackQueue()
        _ = queue.update(event: .startContext(items: context, index: 0, title: nil, clearUpNext: false))
        return QueueMore(queue: queue.view(), albumTitle: albumTitle, queueFeedGuids: queued, releases: releases)
    }

    func testAlbumGivesItsOtherTracksInSequence() {
        let album = release("a", tracks: ["a1", "a2", "a3"])
        let result = more(context: [item("a", "a2"), item("b", "b1")], [album])
        XCTAssertEqual(result.album?.title, "Title a")
        XCTAssertEqual(QueueMore.rest(of: album, without: result.trackGuid).map(\.trackGuid), ["a1", "a3"])
    }

    func testAlbumThatPlaysIsNotAvailable() {
        let album = release("a", tracks: ["a1", "a2"])
        XCTAssertNil(more(context: [item("a", "a1"), item("a", "a2")], [album]).album)
    }

    func testAlbumWithNoOtherTrackIsNotAvailable() {
        XCTAssertTrue(more(context: [item("a", "a1")], [release("a", tracks: ["a1"])]).isEmpty)
    }

    func testAlbumOutsideTheLibraryIsAvailable() {
        let result = more(context: [item("a", "a1"), item("b", "b1")], albumTitle: "From the player", [])
        XCTAssertEqual(result.album, QueueMore.Album(feedGuid: "a", title: "From the player", release: nil))
    }

    func testArtistGivesAReleaseThatIsNotInTheQueue() {
        let releases = [release("a", tracks: ["a1"]), release("b", tracks: ["b1"]), release("c", artist: "Other", tracks: ["c1"]),
                        release("d", tracks: ["d1"])]
        XCTAssertEqual(more(context: [item("a", "a1")], releases).artistRelease?.feedGuid, "b")
        XCTAssertEqual(more(context: [item("a", "a1")], queued: ["b"], releases).artistRelease?.feedGuid, "d")
        XCTAssertNil(more(context: [item("a", "a1")], queued: ["b", "d"], releases).artistRelease)
    }

    func testEpisodeAndEmptyQueueHaveNothing() {
        let releases = [release("a", tracks: ["a1", "a2"])]
        XCTAssertTrue(more(context: [item("a", "a1", group: .podcast)], releases).isEmpty)
        XCTAssertTrue(QueueMore(queue: MusicIndexFFI.PlaybackQueue().view(), albumTitle: nil, queueFeedGuids: [], releases: releases).isEmpty)
    }
}
