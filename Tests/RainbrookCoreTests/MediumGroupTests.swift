import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0149 R-PODSEARCH-5: a queue item and a Library record keep the medium group of their feed. A
/// podcast record opens its page and reads its Library add in the group podcast. The crate case file
/// `api/cases/stored-group-cases.json` owns the stored form. These tests check the parts that the app adds.
final class MediumGroupTests: XCTestCase {
    private let episode = QueueItem(group: .podcast, feedGuid: "s1", trackGuid: "e1", title: "Episode",
                                    audioURL: URL(string: "https://example.org/e1.mp3")!)
    private let show = LibraryRelease(group: .podcast, feedGuid: "s1", title: "Show", artist: "Host",
                                      typeWord: "Show", tracks: [])

    private func answer() -> FakeMusicIndexHTTP.Answer {
        let body = Data("""
        {"data":{"feed_guid":"s1","title":"Show","release_artist":"Host","feed_url":"https://example.org/rss",
        "copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"raw_medium":"podcast"},
        "pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}
        """.utf8)
        return .init(status: 200, retryAfter: nil, body: body)
    }

    private func pagePaths(_ http: FakeMusicIndexHTTP) async -> [String] {
        await http.requestedURLs().map(\.path).filter { $0.contains("/feeds/") }
    }

    func testAQueuedPodcastEpisodeOpensItsPageInTheGroupPodcast() async {
        XCTAssertEqual(episode.libraryAdd, .track(feedGuid: "s1", trackGuid: "e1", group: .podcast))
        XCTAssertEqual(episode.feedPageItem.group, .podcast)
        let song = trackSongSelect(queue: episode, title: "Episode", payload: nil)
        XCTAssertEqual(song?.group, .podcast, "The player song takes the group of its queue item.")
        let open = infoMenuState(input: .player(song: song, trackTitle: "Episode", feedGuid: nil, feed: nil,
                                                supportLinks: [], station: nil), language: "en").groups.first?.entries.first?.action
        XCTAssertEqual(open?.browserRoute, .podcast(target: .show(feedGuid: "s1", title: "Episode")))

        let http = FakeMusicIndexHTTP(Array(repeating: answer(), count: 4))
        _ = try? await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryTracks(for: [episode])
        let paths = await pagePaths(http)
        XCTAssertFalse(paths.isEmpty)
        XCTAssertTrue(paths.allSatisfy { $0.hasPrefix("/podcast/v1/") },
                      "musicindex ADR 0149 R-PODSEARCH-5: a queued episode reads its page in the group podcast: \(paths)")
    }

    /// The binding gives the open event of a Library add. The app makes no open event of its own (musicindex ADR 0117
    /// R-CORE-1).
    func testAPodcastAddTargetOpensItsPageInTheGroupPodcast() async throws {
        let target = LibraryAddTarget.releaseFeed(feedGuid: "s1", group: .podcast)
        XCTAssertEqual(try libraryAddPageOpen(target: target),
                       .open(kind: .release, feedGuid: "s1", trackGuid: nil, group: .podcast))
        XCTAssertEqual(try libraryAddPageOpen(target: .track(feedGuid: "s1", trackGuid: "e1", group: .podcast)),
                       .open(kind: .release, feedGuid: "s1", trackGuid: "e1", group: .podcast))

        let http = FakeMusicIndexHTTP(Array(repeating: answer(), count: 4))
        _ = try? await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: target)
        let paths = await pagePaths(http)
        XCTAssertFalse(paths.isEmpty)
        XCTAssertTrue(paths.allSatisfy { $0.hasPrefix("/podcast/v1/") },
                      "musicindex ADR 0149 R-PODSEARCH-5: a podcast add reads its page in the group podcast: \(paths)")
    }

    func testAPodcastLibraryReleaseOpensItsPageInTheGroupPodcast() async throws {
        let route = show.route
        XCTAssertEqual(route, .podcast(target: .show(feedGuid: "s1", title: "Show")))
        guard case .podcast(let target) = route else { return XCTFail("A Library show has no podcast route.") }
        XCTAssertEqual(rowTargetPageOpen(target: target),
                       .open(kind: .release, feedGuid: "s1", trackGuid: nil, group: .podcast))

        let model = MusicIndexFFI.LibraryModel()
        _ = try? model.update(event: .load(library: nil, follows: nil))
        _ = try? model.update(event: .addRelease(release: show))
        let group = model.view(language: "en").group(feedGuid: "s1")
        XCTAssertEqual(group, .podcast, "The artist read of a Library show uses the group of the release.")
        let http = FakeMusicIndexHTTP(Array(repeating: answer(), count: 4))
        _ = try? await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryPage(feedGuid: "s1", group: try XCTUnwrap(group), explicitItems: .showAll)
        let paths = await pagePaths(http)
        XCTAssertEqual(paths.first.map { $0.hasPrefix("/podcast/v1/") }, true, "\(paths)")
    }

    /// The two reads of the value of an on-demand play: the feed and the track. A podcast queue item reads both in the
    /// group podcast, and a music item reads both in the group music. The node gives 404 on /v1 for a podcast feed.
    func testThePlayValueReadsUseTheGroupOfTheQueueItem() async {
        let music = QueueItem(group: .music, feedGuid: "r1", trackGuid: "t1", title: "Track",
                              audioURL: URL(string: "https://example.org/t1.mp3")!)
        for (item, prefix) in [(episode, "/podcast/v1/feeds/"), (music, "/v1/feeds/")] {
            let http = FakeMusicIndexHTTP(Array(repeating: .init(status: 404, retryAfter: nil, body: Data()), count: 2))
            let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
            _ = try? await client.playFeed(guid: item.feedGuid, group: item.group, now: 0)
            _ = await client.trackValue(feedGuid: item.feedGuid, trackGuid: item.trackGuid, group: item.group,
                                        playID: "p", now: 0)
            let paths = await http.requestedURLs().map(\.path)
            XCTAssertEqual(paths, [prefix + item.feedGuid, prefix + item.feedGuid + "/tracks/" + item.trackGuid],
                           "musicindex ADR 0149 R-PODSEARCH-5: the play value reads use the group of the item.")
        }
        let http = FakeMusicIndexHTTP([.init(status: 404, retryAfter: nil, body: Data())])
        _ = try? await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).playFeed(guid: "s1", group: .podcast, now: 0)
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.map(\.absoluteString),
                       ["\(defaultNode())/podcast/v1/feeds/s1?include=tracks%2Cremote_items%2Cpublisher%2Csource_links%2Csource_ids"])
    }

    func testAMusicRecordKeepsTheMusicRoutes() {
        let release = LibraryRelease(group: .music, feedGuid: "r1", title: "Album", artist: "Artist",
                                     typeWord: "Album", tracks: [])
        XCTAssertEqual(release.route, .release(feedGuid: "r1", title: "Album"))
        let item = QueueItem(group: .music, feedGuid: "r1", trackGuid: "t1", title: "Track",
                             audioURL: URL(string: "https://example.org/t1.mp3")!)
        XCTAssertEqual(item.libraryAdd, .track(feedGuid: "r1", trackGuid: "t1", group: .music))
        XCTAssertEqual(MusicIndexFFI.LibraryModel().view(language: "en").group(feedGuid: "r1"), nil)
    }
}
