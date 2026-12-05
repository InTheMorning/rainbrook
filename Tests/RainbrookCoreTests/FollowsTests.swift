import Foundation
import XCTest
@testable import RainbrookCore

final class FollowsTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors/musicindex")!
        return try Data(contentsOf: url)
    }

    private func answer(_ data: Data, status: Int = 200) -> FakeMusicIndexHTTP.Answer {
        .init(status: status, retryAfter: nil, body: data)
    }

    func testListIdentifiesAddsAndRemovesAllKinds() {
        var list = FollowList()
        let kinds: [Follow.Kind] = [.artistName, .artistPublisher, .playlist, .curator]
        let values = kinds.map { Follow(kind: $0, key: $0.rawValue, name: $0.rawValue) }
        for value in values { list.add(value) }
        XCTAssertEqual(list.follows, values)
        XCTAssertTrue(list.contains(kind: .artistName, key: "artistName"))
        list.add(Follow(kind: .artistName, key: "artistName", name: "Changed"))
        XCTAssertEqual(list.follows, values)
        list.remove(kind: .curator, key: "curator")
        XCTAssertFalse(list.contains(kind: .curator, key: "curator"))
        XCTAssertEqual(list.follows.count, 3)
    }

    func testFileStoreRoundTripAndBadFile() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("follows.json")
        var list = FollowList()
        let kinds: [Follow.Kind] = [.artistName, .artistPublisher, .playlist, .curator]
        for kind in kinds { list.add(Follow(kind: kind, key: kind.rawValue, name: kind.rawValue)) }
        await FollowFileStore(fileURL: url).save(list)
        let loaded = await FollowFileStore(fileURL: url).load()
        XCTAssertEqual(loaded, list)
        try Data("bad json".utf8).write(to: url)
        let bad = await FollowFileStore(fileURL: url).load()
        XCTAssertEqual(bad, FollowList())
    }

    func testReadGetsFeedsForEachKindAndSkipsPlaylistRequest() async throws {
        let byName = try fixture("by-name-feeds")
        let publisher = try fixture("publisher-feed")
        let http = FakeMusicIndexHTTP([answer(byName), answer(publisher), answer(publisher)])
        let client = MusicIndexClient(http: http)
        let follows = FollowList(follows: [
            Follow(kind: .artistName, key: "artist-key", name: "Artist"),
            Follow(kind: .artistPublisher, key: "publisher-guid", name: "Artist"),
            Follow(kind: .curator, key: "publisher-guid", name: "Curator"),
            Follow(kind: .playlist, key: "playlist-guid", name: "Playlist")
        ])
        var result = FollowedFeeds()
        XCTAssertTrue(result.isDue(now: 10))
        await result.read(follows, client: client, now: 10)
        let artist = follows.follows[0]
        let publisherArtist = follows.follows[1]
        let curator = follows.follows[2]
        let playlist = follows.follows[3]
        XCTAssertEqual(result.feeds[artist], ["feed-1", "feed-2"])
        XCTAssertEqual(result.feeds[publisherArtist], ["publisher-guid", "album-guid", "playlist-guid"])
        XCTAssertEqual(result.feeds[curator], ["publisher-guid", "album-guid", "playlist-guid"])
        XCTAssertEqual(result.feeds[playlist], ["playlist-guid"])
        XCTAssertEqual(result.allFeeds, ["feed-1", "feed-2", "publisher-guid", "album-guid", "playlist-guid"])
        XCTAssertEqual(result.readAt, 10)
        XCTAssertFalse(result.isDue(now: 10 + 3599))
        XCTAssertTrue(result.isDue(now: 10 + 3600))
        let callCount = await http.callCount()
        XCTAssertEqual(callCount, 3)
    }

    func testFailureKeepsPreviousFeedsAndDoesNotAdvanceReadTime() async throws {
        let firstHTTP = FakeMusicIndexHTTP([answer(try fixture("by-name-feeds"))])
        let follow = Follow(kind: .artistName, key: "artist-key", name: "Artist")
        let list = FollowList(follows: [follow])
        var result = FollowedFeeds()
        await result.read(list, client: MusicIndexClient(http: firstHTTP), now: 10)
        let oldFeeds = result.feeds[follow]
        let failedHTTP = FakeMusicIndexHTTP([answer(Data(), status: 500)])
        await result.read(list, client: MusicIndexClient(http: failedHTTP), now: 20)
        XCTAssertEqual(result.feeds[follow], oldFeeds)
        XCTAssertEqual(result.readAt, 10)
    }

    // ADR 0037 §Follows item 4: the feeds of a removed follow are not followed feeds.
    func testRemovedFollowLosesItsFeeds() async {
        let playlist = Follow(kind: .playlist, key: "playlist-guid", name: "Playlist")
        let other = Follow(kind: .playlist, key: "other-guid", name: "Other")
        var list = FollowList(follows: [playlist, other])
        var result = FollowedFeeds()
        await result.read(list, client: MusicIndexClient(http: FakeMusicIndexHTTP([])), now: 10)
        XCTAssertEqual(result.allFeeds, ["playlist-guid", "other-guid"])
        list.remove(kind: .playlist, key: "other-guid")
        await result.read(list, client: MusicIndexClient(http: FakeMusicIndexHTTP([])), now: 20)
        XCTAssertEqual(result.allFeeds, ["playlist-guid"])
        XCTAssertNil(result.feeds[other])
    }
}
