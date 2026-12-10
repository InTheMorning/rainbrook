import Foundation
import XCTest
@testable import RainbrookCore

final class LibraryMigrationFixtureTests: XCTestCase {
    func testCurrentSwiftFixturesKeepTheExpectedLibraryAndFollows() throws {
        let folder = try XCTUnwrap(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        let audio = URL(string: "https://example.org/audio.mp3")!
        let inputs = try JSONDecoder().decode(LibraryArtistInputs.self, from: Data(#"{"releaseArtist":"Public artist","releaseArtistSource":"itunes_author","publishers":[]}"#.utf8))
        func track(_ key: String, feed: String) -> LibraryTrack {
            LibraryTrack(feedGuid: feed, trackGuid: key, title: key, artist: "Public artist",
                         releaseTitle: feed, typeWord: "Album", releaseDate: Date(timeIntervalSince1970: 100),
                         durationSeconds: 120, audioURL: audio, artistInputs: inputs, trackCount: 2)
        }
        let release = LibraryRelease(feedGuid: "public-release", title: "Public release", artist: "Public artist",
                                     typeWord: "Album", tracks: [track("public-1", feed: "public-release"),
                                                                track("public-2", feed: "public-release")],
                                     artistInputs: inputs, trackCount: 2)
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
        let privateRelease = LibraryRelease(privateFeed: music, source: source, makeKey: key)
        let privateShow = LibraryRelease(privateFeed: show, source: PrivateFeedSource(url: show.url), makeKey: key)
        let contents = LibraryContents(releases: [release, privateRelease, privateShow],
                                       singleTracks: [track("single-track", feed: "other-release")])
        let follows = FollowList(follows: [
            Follow(kind: .artistName, key: "public artist", name: "Public artist"),
            Follow(kind: .artistPublisher, key: "publisher", name: "Publisher"),
            Follow(kind: .playlist, key: "playlist", name: "Playlist"),
            Follow(kind: .curator, key: "curator", name: "Curator")
        ])
        let decoder = JSONDecoder()
        let savedLibrary = try decoder.decode(LibraryContents.self, from: Data(contentsOf:
            folder.appendingPathComponent("library-swift.json")))
        let savedFollows = try decoder.decode(FollowList.self, from: Data(contentsOf:
            folder.appendingPathComponent("follows-swift.json")))
        XCTAssertEqual(savedLibrary, contents)
        XCTAssertEqual(savedFollows, follows)
        XCTAssertEqual(contents.releases.map(\.feedGuid), ["public-release", "private:00000000-0000-4000-8000-000000000001", "private:00000000-0000-4000-8000-000000000004"])
        XCTAssertEqual(contents.allTracks.count, 6)
        XCTAssertEqual(follows.follows.count, 4)
    }
}
