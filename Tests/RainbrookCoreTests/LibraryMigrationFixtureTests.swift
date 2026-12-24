import Foundation
import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class LibraryMigrationFixtureTests: XCTestCase {
    func testCurrentSwiftFixturesKeepTheExpectedLibraryAndFollows() throws {
        let folder = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        let audio = URL(string: "https://example.org/audio.mp3")!
        func track(_ key: String, feed: String) -> LibraryTrack {
            var track = LibraryTrack(group: .music, feedGuid: feed, trackGuid: key, title: key, artist: "Public artist",
                         releaseTitle: feed, typeWord: "Album", releaseDate: Date(timeIntervalSince1970: 100),
                         durationSeconds: 120, audioURL: audio, trackCount: 2)
            track.artistInputs = .init(releaseArtist: "Public artist", releaseArtistSource: "itunes_author", publishers: [])
            return track
        }
        var release = LibraryRelease(group: .music, feedGuid: "public-release", title: "Public release", artist: "Public artist",
                                     typeWord: "Album", tracks: [track("public-1", feed: "public-release"),
                                                                track("public-2", feed: "public-release")],
                                     trackCount: 2)
        release.artistInputs = .init(releaseArtist: "Public artist", releaseArtistSource: "itunes_author", publishers: [])
        var next = 0
        func key() -> UUID {
            next += 1
            return UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", next))!
        }
        let music = try PrivateFeedVector.parsed(0)
        var show = try PrivateFeedVector.parsed(1)
        show.items = Array(show.items.prefix(1))
        let source = PrivateFeedSource(url: music.url, etag: "tag", lastModified: "date",
                                       lastFetch: Date(timeIntervalSince1970: 5000), lastResult: .added)
        var privateRelease = LibraryRelease(privateFeed: music, source: source, makeKey: key)
        // The stored file comes from an app that gave no channel author to a track with no item author.
        // A load keeps the stored artist, so the expected track keeps the empty artist of that file.
        privateRelease.tracks[0].artist = ""
        let privateShow = LibraryRelease(privateFeed: show, source: PrivateFeedSource(url: show.url), makeKey: key)
        let releases = [release, privateRelease, privateShow]
        let singleTracks = [track("single-track", feed: "other-release")]
        let allTracks = releases.flatMap(\.tracks) + singleTracks
        let follows = [
            Follow(kind: .artistName, key: "public artist", name: "Public artist"),
            Follow(kind: .artistPublisher, key: "publisher", name: "Publisher"),
            Follow(kind: .playlist, key: "playlist", name: "Playlist"),
            Follow(kind: .curator, key: "curator", name: "Curator")
        ]
        let model = MusicIndexFFI.LibraryModel()
        _ = try model.update(event: .load(
            library: Data(contentsOf: folder.appendingPathComponent("library-swift.json")),
            follows: Data(contentsOf: folder.appendingPathComponent("follows-swift.json"))))
        let saved = model.view(language: "en")
        XCTAssertEqual(saved.releases.count, releases.count)
        for (actual, expected) in zip(saved.releases, releases) {
            assertSourceEqual(actual.source, expected.source)
            var actual = actual
            var expected = expected
            actual.source = nil
            expected.source = nil
            actual.tracks = []
            expected.tracks = []
            XCTAssertEqual(actual, expected)
        }
        XCTAssertEqual(saved.singleTracks, singleTracks)
        XCTAssertEqual(saved.allTracks.count, allTracks.count)
        for (actual, expected) in zip(saved.allTracks, allTracks) {
            assertSourceEqual(actual.source, expected.source)
            var actual = actual
            var expected = expected
            actual.source = nil
            expected.source = nil
            // The stored file has no candidates, so the crate gives one candidate with no type from the audio URL.
            expected.candidates = TrackSources.candidates(audioURL: expected.audioUrl)
            // The stored file has no songs state, so the state stays unknown and an episode gets no auto-boost (ADR 0047).
            expected.hasSongs = nil
            XCTAssertEqual(actual, expected)
        }
        XCTAssertEqual(saved.follows, follows)
        XCTAssertEqual(releases.map(\.feedGuid), ["public-release", "private:00000000-0000-4000-8000-000000000001", "private:00000000-0000-4000-8000-000000000004"])
        XCTAssertEqual(allTracks.count, 6)
        XCTAssertEqual(follows.count, 4)
    }

    private func assertSourceEqual(_ actual: String?, _ expected: String?, file: StaticString = #filePath, line: UInt = #line) {
        func object(_ source: String?) -> NSDictionary? {
            source.flatMap { try? JSONSerialization.jsonObject(with: Data($0.utf8)) as? NSDictionary }
        }
        XCTAssertEqual(object(actual), object(expected), file: file, line: line)
    }
}
