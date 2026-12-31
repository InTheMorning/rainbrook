import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryAddTargetTests: XCTestCase {
    private func answer(_ body: String, status: Int = 200, explicit: Bool = false) -> FakeMusicIndexHTTP.Answer {
        guard status == 200 else { return .init(status: status, retryAfter: nil, body: Data(body.utf8)) }
        var object = try! JSONSerialization.jsonObject(with: Data(body.utf8)) as! [String: Any]
        var data = object["data"] as! [String: Any]
        data["created_at"] = 0
        data["updated_at"] = 0
        data["explicit"] = explicit
        if data["track_guid"] != nil { data["feed_title"] = "Release" }
        else { data["feed_url"] = "https://example.org/rss"; data["copy_count"] = 0 }
        object["data"] = data
        object["pagination"] = ["has_more": false]
        object["meta"] = ["api_version": "v1", "node_pubkey": "test"]
        return .init(status: status, retryAfter: nil, body: try! JSONSerialization.data(withJSONObject: object))
    }

    private let feed = #"{"data":{"feed_guid":"r","title":"Release","release_artist":"Artist","release_kind":"ep","release_date":123,"image_url":"https://example.org/art.jpg","tracks":[{"track_guid":"t","title":"Track"}]}}"#
    private let track = #"{"data":{"feed_guid":"r","track_guid":"t","title":"Track","enclosure_url":"https://example.org/t.mp3","duration_secs":42}}"#

    func testReleaseWithNoValidAudioURLGivesUnplayableRelease() throws {
        let release = FeedPageRelease(isExplicit: false, feedGuid: "r", title: "Release", releaseDate: nil, imageUrl: nil,
                                      releaseKind: nil, trackCount: 1, typeWord: nil, releaseArtist: nil,
                                      releaseArtistSource: nil, publishers: [])
        let item = FeedPageItem(isExplicit: false, group: .music, feedGuid: "r", trackGuid: "t", title: "Track", artist: nil,
                                imageUrl: nil, audioUrl: "relative.mp3", candidates: [], versions: [], durationSecs: nil)
        let row = FeedPageRow(playBlock: nil, isExplicit: false, id: 0, feedGuid: "r", trackGuid: "t", title: "Track", titleIsFallback: false, artist: nil,
                             artistIsFallback: false, durationSecs: nil, imageUrl: nil,
                             pending: false, item: item, queueIndex: 0)
        let page = FeedPageView(hasLiveItem: false, isWithheld: false, explicitNote: nil, hiddenCount: 0, explicitUnknown: false,
                                group: .music, kind: .release, state: .idle, header: nil, footer: nil, release: release, rows: [row], canPlay: true, addReleaseReason: nil)
        XCTAssertThrowsError(try libraryAddItems(target: .releaseFeed(feedGuid: "r", group: .music), page: page)) {
            XCTAssertEqual($0 as? LibraryAddError, .UnplayableRelease)
        }
    }

    /// A selection on a release page gives the loaded page with its rows. The crate uses the page row of the track,
    /// and the selected item only when the page has no such row (Rainbrook ADR 0044). Here only the row has an audio
    /// candidate.
    func testASelectedTrackUsesTheRowOfTheLoadedPage() throws {
        let release = FeedPageRelease(isExplicit: false, feedGuid: "r", title: "Release", releaseDate: nil, imageUrl: nil,
                                      releaseKind: nil, trackCount: 1, typeWord: nil, releaseArtist: nil,
                                      releaseArtistSource: nil, publishers: [])
        let selected = FeedPageItem(isExplicit: false, group: .music, feedGuid: "r", trackGuid: "t", title: "Track", artist: nil,
                                    imageUrl: nil, audioUrl: "relative.mp3", candidates: [], versions: [], durationSecs: nil)
        var current = selected
        current.audioUrl = "https://example.org/t.mp3"
        current.candidates = [MediaCandidate(kind: .enclosure, mimeType: nil, sources: ["https://example.org/t.mp3"])]
        let row = FeedPageRow(playBlock: nil, isExplicit: false, id: 0, feedGuid: "r", trackGuid: "t", title: "Track", titleIsFallback: false, artist: nil,
                              artistIsFallback: false, durationSecs: nil, imageUrl: nil,
                              pending: false, item: current, queueIndex: 0)
        let page = FeedPageView(hasLiveItem: false, isWithheld: false, explicitNote: nil, hiddenCount: 0, explicitUnknown: false,
                                group: .music, kind: .release, state: .idle, header: nil, footer: nil, release: release,
                                rows: [row], canPlay: true, addReleaseReason: nil)
        let track = try XCTUnwrap(LibraryTrack(item: selected, page: page))
        XCTAssertEqual(track.audioURL.absoluteString, "https://example.org/t.mp3")
        var empty = page
        empty.rows = []
        XCTAssertNil(LibraryTrack(item: selected, page: empty), "With no page row, the crate uses the selected item.")
    }

    func testTracksAndReleaseTargetsMakeNoRequest() async throws {
        let http = FakeMusicIndexHTTP([])
        let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
        let track = LibraryTrack(group: .music, feedGuid: "r", trackGuid: "t", title: "Track", artist: "Artist", releaseTitle: "Release",
                                 typeWord: "EP", audioURL: URL(string: "https://example.org/t.mp3")!)
        let release = LibraryRelease(group: .music, feedGuid: "r", title: "Release", artist: "Artist", typeWord: "EP", tracks: [track])
        let tracks = try await client.libraryItems(for: .tracks(tracks: [track]))
        let album = try await client.libraryItems(for: .release(release: release))
        XCTAssertEqual(tracks, .tracks(tracks: [track]))
        XCTAssertEqual(album, .release(release: release))
        let calls = await http.callCount()
        XCTAssertEqual(calls, 0)
    }

    func testTrackTargetReadsFeedAndTrackWithReleaseData() async throws {
        let http = FakeMusicIndexHTTP([answer(feed), answer(track)])
        let result = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: .track(feedGuid: "r", trackGuid: "t", group: .music))
        guard case .tracks(let tracks) = result else { return XCTFail("Expected tracks") }
        let value = try XCTUnwrap(tracks.first)
        XCTAssertEqual(tracks.count, 1)
        XCTAssertEqual(value.feedGuid, "r")
        XCTAssertEqual(value.trackGuid, "t")
        XCTAssertEqual(value.title, "Track")
        XCTAssertEqual(value.artist, "", "musicindex ADR 0122 R-CLIENT-3 item 1: the release artist is no fallback.")
        XCTAssertEqual(value.releaseTitle, "Release")
        XCTAssertEqual(value.typeWord, "EP")
        XCTAssertEqual(value.releaseDate, 123)
        XCTAssertEqual(value.artworkUrl, "https://example.org/art.jpg")
        XCTAssertEqual(value.audioURL.absoluteString, "https://example.org/t.mp3")
        XCTAssertEqual(value.durationSeconds, 42)
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.map(\.path), ["/v1/feeds/r", "/v1/feeds/r/tracks/t"])
    }

    /// musicindex ADR 0164 R-EXPLICIT-3 item 5: an add reads the page with each explicit track, so the setting of the
    /// app does not change the result.
    func testAddOfOneExplicitTrackSavesIt() async throws {
        let http = FakeMusicIndexHTTP([answer(feed, explicit: true), answer(track, explicit: true)])
        let client = MusicIndexClient(http: http, scene: await SceneActivity(isActive: true))
        let items = try await client.libraryItems(for: .track(feedGuid: "r", trackGuid: "t", group: .music))
        guard case .tracks(let tracks) = items else { return XCTFail("Expected tracks") }
        XCTAssertEqual(tracks.map(\.trackGuid), ["t"])
    }

    func testExplicitFeedIsWithheldUnlessShownOrSaved() async throws {
        let empty = SavedItems(feedGuids: [], tracks: [:])
        let saved = SavedItems(feedGuids: ["r"], tracks: [:])
        for (show, items) in [(false, empty), (true, empty), (false, saved)] {
            let http = FakeMusicIndexHTTP([answer(feed, explicit: true), answer(track, explicit: true)])
            let runner = ListRunner(list: FeedPage(baseUrl: "https://example.org"), http: http)
            let page = try await runner.resolved(kind: .release, feedGuid: "r", group: .music,
                                                 explicitItems: PageExplicitItems(show: show, saved: items))
            let hidden = !show && items == empty
            XCTAssertEqual(page.isWithheld, hidden)
            XCTAssertEqual(page.header?.title, "Release")
            XCTAssertEqual(page.explicitNote != nil, hidden)
            XCTAssertEqual(page.rows.compactMap(\.item?.trackGuid), hidden ? [] : ["t"])
            if hidden {
                XCTAssertNil(page.header?.imageUrl)
                XCTAssertTrue(page.header?.actions.menu.contains(.share) == true)
                let calls = await http.callCount()
                XCTAssertEqual(calls, 1)
            }
        }
    }

    /// musicindex ADR 0164 R-EXPLICIT-3 item 5: a Library change goes to each open page, and a removal hides the rows again.
    func testALibraryChangeGoesToEachOpenPage() async throws {
        let album = #"{"data":{"feed_guid":"r","title":"Release","tracks":[{"track_guid":"t","title":"Track","explicit":false},{"track_guid":"hidden","title":"Hidden","explicit":true}]}}"#
        let hidden = track.replacingOccurrences(of: "\"t\"", with: "\"hidden\"")
        let empty = SavedItems(feedGuids: [], tracks: [:])
        let updates = await ValueUpdates(empty)
        let pages = [PageRecord(), PageRecord()]
        let answers = [answer(album), answer(track), answer(hidden, explicit: true)]
        let tasks = pages.map { record in
            Task { @MainActor in
                let http = FakeMusicIndexHTTP(answers)
                let runner = ListRunner(list: FeedPage(baseUrl: "https://example.org"), http: http)
                await runner.follow(kind: .release, feedGuid: "r", group: .music, showExplicit: false, savedItems: updates,
                                    client: nil, scene: SceneActivity(isActive: true)) { record.page = $0 }
            }
        }
        defer { tasks.forEach { $0.cancel() } }
        for page in pages { try await page.wait(for: ["t"]) }
        await updates.send(SavedItems(feedGuids: ["r"], tracks: [:]))
        for page in pages { try await page.wait(for: ["t", "hidden"]) }
        let block = await pages[0].page?.rows.last?.playBlock
        XCTAssertNotNil(block)
        await updates.send(empty)
        for page in pages { try await page.wait(for: ["t"]) }
    }

    @MainActor private final class PageRecord {
        var page: FeedPageView?
        nonisolated init() {}

        func wait(for tracks: [String]) async throws {
            for _ in 0..<200 {
                if page?.rows.compactMap(\.item?.trackGuid) == tracks { return }
                try await Task.sleep(for: .milliseconds(10))
            }
            XCTFail("musicindex ADR 0164 R-EXPLICIT-3 item 5: the open page shows \(String(describing: page?.rows.map(\.item?.trackGuid))), "
                    + "not \(tracks). Send each change of the saved items to the page in ListRunner.follow.")
        }
    }

    func testReleaseWithOneExplicitTrackGivesANoteAndAnAddSavesEachTrack() async throws {
        let album = #"{"data":{"feed_guid":"r","title":"Release","tracks":[{"track_guid":"t","title":"Track","explicit":false},{"track_guid":"hidden","title":"Hidden","explicit":true}]}}"#
        let http = FakeMusicIndexHTTP([answer(album), answer(track)])
        let runner = ListRunner(list: FeedPage(baseUrl: "https://example.org"), http: http)
        let setting = PageExplicitItems(show: false, saved: SavedItems(feedGuids: [], tracks: [:]))
        let page = try await runner.resolved(kind: .release, feedGuid: "r", group: .music, explicitItems: setting)
        XCTAssertFalse(page.isWithheld)
        XCTAssertNotNil(page.explicitNote)
        XCTAssertEqual(page.hiddenCount, 1)
        XCTAssertEqual(page.queue()?.items.map(\.trackGuid), ["t"])
        let paths = await http.requestedURLs().map(\.path)
        XCTAssertEqual(paths, ["/v1/feeds/r", "/v1/feeds/r/tracks/t"])

        // musicindex ADR 0164 R-EXPLICIT-3 item 10: the page that hides a track gives no release. The app reads the page
        // again and saves each track with its mark.
        XCTAssertTrue(page.canAddRelease)
        XCTAssertEqual(Set(MoreAction.allCases.filter(page.savesHiddenTracks)), [.addToLibrary, .download])
        let target = LibraryAddTarget.releaseFeed(feedGuid: "r", group: .music)
        XCTAssertThrowsError(try libraryAddItems(target: target, page: page)) {
            XCTAssertEqual($0 as? LibraryAddError, .HiddenTracks)
        }
        let hidden = #"{"data":{"feed_guid":"r","track_guid":"hidden","title":"Hidden","explicit":true,"enclosure_url":"https://example.org/hidden.mp3"}}"#
        let addHTTP = FakeMusicIndexHTTP([answer(album), answer(track), answer(hidden)],
                                        optionsAnswer: .init(status: 200, retryAfter: nil, body: Data()))
        let added = try await MusicIndexClient(http: addHTTP, scene: await SceneActivity(isActive: true)).libraryItems(for: target)
        guard case .release(let release) = added else { return XCTFail("Expected a release") }
        XCTAssertEqual(release.tracks.map(\.trackGuid), ["t", "hidden"])
        XCTAssertEqual(release.tracks.map(\.isExplicit), [false, true])
        // Download All selected the one track that shows. The Library gets the complete release.
        let addition = LibraryAddition(release: release, tracks: release.tracks, isDownload: true, selected: page.rows.count)
        XCTAssertEqual(addition.libraryEvents(number: 1), [.addRelease(release: release)])
    }

    func testTrackTargetSendsItsGuidAndReadsOnlyThatTrack() async throws {
        let album = #"{"data":{"feed_guid":"r","title":"Release","release_artist":"Artist","release_kind":"ep","tracks":[{"track_guid":"first","title":"First"},{"track_guid":"t","title":"Track"},{"track_guid":"last","title":"Last"}]}}"#
        let http = FakeMusicIndexHTTP([answer(album), answer(track)])
        let result = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: .track(feedGuid: "r", trackGuid: "t", group: .music))
        guard case .tracks(let tracks) = result else { return XCTFail("Expected tracks") }
        XCTAssertEqual(tracks.map(\.trackGuid), ["t"])
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.map(\.path), ["/v1/feeds/r", "/v1/feeds/r/tracks/t"])
    }

    func testTrackTargetWithNoEntryForItsGuidThrowsUnresolvedTrack() async throws {
        let http = FakeMusicIndexHTTP([answer(feed)])
        do {
            _ = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: .track(feedGuid: "r", trackGuid: "missing", group: .music))
            XCTFail("Expected an unresolved track error")
        } catch { XCTAssertEqual(error as? LibraryAddError, .UnresolvedTrack) }
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.map(\.path), ["/v1/feeds/r"])
    }

    func testReleaseFeedTargetReadsPlayableTracks() async throws {
        let http = FakeMusicIndexHTTP([answer(feed), answer(track)], optionsAnswer: .init(status: 200, retryAfter: nil, body: Data()))
        let result = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: .releaseFeed(feedGuid: "r", group: .music))
        guard case .release(let release) = result else { return XCTFail("Expected a release") }
        XCTAssertEqual(release.feedGuid, "r")
        XCTAssertEqual(release.title, "Release")
        XCTAssertEqual(release.artist, "Artist")
        XCTAssertEqual(release.typeWord, "EP")
        XCTAssertEqual(release.releaseDate, 123)
        XCTAssertEqual(release.artworkUrl, "https://example.org/art.jpg")
        XCTAssertEqual(release.tracks.map(\.trackGuid), ["t"])
        let options = URL(string: nodeOptionsUrl(baseUrl: defaultNode()))
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.filter { $0 != options }.map(\.path), ["/v1/feeds/r", "/v1/feeds/r/tracks/t"])
    }

    func testFailedReadsThrow() async throws {
        for target in [LibraryAddTarget.track(feedGuid: "r", trackGuid: "t", group: .music), .releaseFeed(feedGuid: "r", group: .music)] {
            let http = FakeMusicIndexHTTP([answer("", status: 500)], optionsAnswer: .init(status: 200, retryAfter: nil, body: Data()))
            do {
                _ = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: target)
                XCTFail("Expected a read error")
            } catch { XCTAssertEqual(error as? LibraryAddError, .UnplayableRelease) }
        }
        let http = FakeMusicIndexHTTP([answer(feed), answer("", status: 500)])
        do {
            _ = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: .track(feedGuid: "r", trackGuid: "t", group: .music))
            XCTFail("Expected a track read error")
        } catch { XCTAssertEqual(error as? LibraryAddError, .UnplayableRelease) }
    }

    func testUnplayableReleaseAndUnresolvedTrackThrow() async throws {
        let unplayable = #"{"data":{"feed_guid":"r","track_guid":"t","title":"Track"}}"#
        for target in [LibraryAddTarget.track(feedGuid: "r", trackGuid: "t", group: .music), .releaseFeed(feedGuid: "r", group: .music)] {
            let http = FakeMusicIndexHTTP([answer(feed), answer(unplayable)], optionsAnswer: .init(status: 200, retryAfter: nil, body: Data()))
            do {
                _ = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: target)
                XCTFail("Expected an unplayable item error")
            } catch {
                let expected: LibraryAddError
                if case .track = target { expected = .UnresolvedTrack } else { expected = .UnplayableRelease }
                XCTAssertEqual(error as? LibraryAddError, expected)
            }
        }
    }

    private func searchRow(_ entity: SearchRowEntity, id: String, target: SearchListRowTarget) -> SearchListRow {
        SearchListRow(isExplicit: false, id: id, entity: entity, entityId: id, feedGuid: "r", feedTitle: nil, title: "Title", typeWord: nil,
                      dot: .track, hollow: false, linkState: nil, subtitle: nil, subtitleIsFallback: false, imageUrl: nil,
                      pubDate: nil, durationSecs: nil, target: target)
    }

    /// Defect of 2026-12-19: "Add to Library" on a row of the scope "Podcasts" failed. A show and an episode read their
    /// page in the group podcast (musicindex ADR 0149 R-PODSEARCH-1 item 5), and the Library keeps a show as a release
    /// (open point 4).
    func testPodcastSearchRowsAddInTheGroupPodcast() {
        let show = searchRow(.feed, id: "r", target: .show(feedGuid: "r", title: "Show"))
        let episode = searchRow(.track, id: "t", target: .episode(feedGuid: "r", trackGuid: "t", title: "Episode"))
        XCTAssertEqual(show.libraryAdd, .releaseFeed(feedGuid: "r", group: .podcast))
        XCTAssertEqual(episode.libraryAdd, .track(feedGuid: "r", trackGuid: "t", group: .podcast))
        let release = searchRow(.feed, id: "r", target: .release(feedGuid: "r", title: "Release"))
        let track = searchRow(.track, id: "t", target: .track(feedGuid: "r", trackGuid: "t", title: "Track"))
        XCTAssertEqual(track.target.route, .release(feedGuid: "r", title: "Track", trackGuid: "t"))
        XCTAssertEqual(release.libraryAdd, .releaseFeed(feedGuid: "r", group: .music))
        XCTAssertEqual(track.libraryAdd, .track(feedGuid: "r", trackGuid: "t", group: .music))
        XCTAssertNil(searchRow(.feed, id: "p", target: .playlist(feedGuid: "p", title: "Playlist")).libraryAdd)
        XCTAssertEqual(SearchListRowTarget.show(feedGuid: "r", title: "Show").route.libraryFeedGuid, "r")
        XCTAssertNil(SearchListRowTarget.episode(feedGuid: "r", trackGuid: "t", title: "Episode").route.libraryFeedGuid)
    }

    func testPodcastAddReadsThePageInTheGroupPodcast() async throws {
        let http = FakeMusicIndexHTTP([answer(feed), answer(track)])
        let items = try await MusicIndexClient(http: http, scene: await SceneActivity(isActive: true)).libraryItems(for: .track(feedGuid: "r", trackGuid: "t", group: .podcast))
        guard case .tracks(let tracks) = items else { return XCTFail("Expected tracks") }
        XCTAssertEqual(tracks.map(\.trackGuid), ["t"])
        let options = URL(string: nodeOptionsUrl(baseUrl: defaultNode()))
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.filter { $0 != options }.map(\.path), ["/podcast/v1/feeds/r", "/podcast/v1/feeds/r/tracks/t"])
    }
}
