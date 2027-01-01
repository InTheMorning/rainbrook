import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryRunnerTests: XCTestCase {
    func testViewReaderReturnsTheFirstViewAndSkipsAnUnchangedView() {
        let model = MusicIndexFFI.LibraryModel()
        var reader = LibraryViewReader()

        XCTAssertNotNil(reader.read(model: model, language: "en"))
        XCTAssertNil(reader.read(model: model, language: "en"))
    }

    func testViewReaderSkipsPlayTimeForATrackOutsideNew() throws {
        let model = MusicIndexFFI.LibraryModel()
        let track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "Track", artist: "Artist",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        _ = try model.update(event: .addTrack(track: track))
        var reader = LibraryViewReader()
        let first = try XCTUnwrap(reader.read(model: model, language: "en"))
        XCTAssertEqual(first.singleTracks, [track])
        XCTAssertEqual(first.lists.new.count, 0)

        _ = try model.update(event: .played(trackGuid: track.trackGuid, playedMs: 5_000, durationMs: 180_000))

        XCTAssertNil(reader.read(model: model, language: "en"))
    }

    func testViewReaderReturnsAViewAfterAReleaseOrLanguageChange() throws {
        let model = MusicIndexFFI.LibraryModel()
        var reader = LibraryViewReader()
        XCTAssertNotNil(reader.read(model: model, language: "en"))
        let release = LibraryRelease(group: .music, feedGuid: "f", title: "Release", artist: "Artist",
                                     typeWord: "Album", tracks: [], trackCount: 0)

        _ = try model.update(event: .addRelease(release: release))

        let updated = try XCTUnwrap(reader.read(model: model, language: "en"))
        XCTAssertEqual(updated.releases.map(\.feedGuid), [release.feedGuid])
        XCTAssertNil(reader.read(model: model, language: "en"))
        XCTAssertNotNil(reader.read(model: model, language: "fr"))
        XCTAssertNil(reader.read(model: model, language: "fr"))
    }

    func testNewViewReaderReturnsAViewOfAReplacementModelWithTheSameRevision() {
        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: "https://first.example.org")
        var reader = LibraryViewReader()
        XCTAssertNotNil(reader.read(model: model, language: "en"))

        let replacement = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: "https://second.example.org")
        XCTAssertEqual(replacement.viewRevision(), model.viewRevision())
        reader = LibraryViewReader()

        XCTAssertNotNil(reader.read(model: replacement, language: "en"))
    }

    func testSendFeedsResponseBackToLibraryModel() async throws {
        let body = Data(#"{"data":[{"feed_guid":"feed-1","feed_url":"https://example.org/rss","title":"First","copy_count":0,"created_at":0,"updated_at":0,"explicit":false},{"feed_guid":"feed-2","feed_url":"https://example.org/rss2","title":"Second","copy_count":0,"created_at":0,"updated_at":0,"explicit":false}],"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}"#.utf8)
        let http = LibraryHTTP(body: body, fails: false)
        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: "https://example.org")
        let runner = ListRunner(list: LibraryIO(model: model, save: { _ in }), http: http, clock: { 1000 })
        let result = try await Self.read(runner)
        XCTAssertEqual(result.followedFeeds, ["feed-1", "feed-2"])
        XCTAssertEqual(result.followedFeedsByFollow.first?.feedGuids, ["feed-1", "feed-2"])
        XCTAssertEqual(result.followedFeedsByFollow.first?.key, "artist-key")
        XCTAssertEqual(result.followedFeedsState, .idle)
        let urls = await http.urls
        XCTAssertEqual(urls.map(\.path), ["/v1/feeds/by-name", "/v1/feeds/feed-1", "/v1/feeds/feed-2"])
    }

    /// ADR 0058 item 34: the Live section of an artist page needs no earlier open of **My Stations**. The stored segment
    /// of the Live tab is **Music** here, and that list reads no item of a follow.
    @MainActor
    func testAnArtistPageGivesTheLiveRowWithNoEarlierOpenOfMyStations() async throws {
        let base = URL(string: "https://example.org")!
        let feeds = #"{"data":[{"feed_guid":"feed-1","feed_url":"https://example.org/rss","title":"First","copy_count":0,"created_at":0,"updated_at":0,"explicit":false}],"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}"#
        let library = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: base.absoluteString)
        let runner = ListRunner(list: LibraryIO(model: library, save: { _ in }),
                                http: LibraryHTTP(body: Data(feeds.utf8), fails: false), clock: { 1000 })
        let followed = try await Self.read(runner).followedFeeds
        let follow = Follow(kind: .artistName, key: "artist-key", name: "Artist")
        let defaults = UserDefaults(suiteName: "artist-live-\(UUID())")!
        let preferences = ListPreferences(defaults: defaults)
        preferences.setLiveSegment(.music)
        for (segment, expected) in [(nil, []), (LiveSegment.myStations, ["live-1"])] as [(LiveSegment?, [String])] {
            let http = LiveItemHTTP()
            let filter = SavedCatalogFilter(defaults: defaults)
            let live = LiveTabModel(client: MusicIndexClient(http: http, base: base, savedFilter: filter, scene: await SceneActivity(isActive: true)), http: http,
                                    base: base, filter: filter, preferences: preferences,
                                    scene: SceneActivity(isActive: true), fixedSegment: segment)
            let run = Task { await live.run(feeds: { followed }, stationFeeds: { [] }, received: { _ in }) }
            for _ in 0..<1_000 where live.view.readAtMs == nil && live.view.music.readAtMs == nil {
                try await Task.sleep(for: .milliseconds(2))
            }
            XCTAssertEqual(library.liveRows(follow: follow, liveTab: live.view).map(\.id), expected,
                           "ADR 0058 item 34: the artist page must read My Stations.")
            run.cancel()
            await run.value
            await live.runner.send(.closed)
        }
        XCTAssertEqual(preferences.liveSegment, .music)
    }

    func testTransportErrorFeedsNetworkFailedBackToLibraryModel() async throws {
        let http = LibraryHTTP(body: Data(), fails: true)
        let model = MusicIndexFFI.LibraryModel()
        let runner = ListRunner(list: LibraryIO(model: model, save: { _ in }), http: http, clock: { 1000 })
        let result = try await Self.read(runner)
        guard case .failed = result.followedFeedsState else { return XCTFail("Expected a failed read.") }
        XCTAssertNil(result.followedFeedsReadAt)
        XCTAssertTrue(result.followedFeeds.isEmpty)
        let calls = await http.urls.count
        XCTAssertEqual(calls, 2, "musicindex ADR 0125 R-API-4: the crate sends a read again one time after a transport error.")
    }

    func testRunnerWritesLibraryAndFollowEffectBytes() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = JSONFileStore<Data>(fileURL: folder.appendingPathComponent("library.json"), empty: Data())
        let follows = FollowFileStore(fileURL: folder.appendingPathComponent("follows.json"))
        let model = MusicIndexFFI.LibraryModel()
        let io = LibraryIO(model: model, save: { effect in
            switch effect {
            case .saveLibrary(let data): try store.writeBytes(data)
            case .saveFollows(let data): follows.saveBytes(data)
            default: XCTFail("Expected a save effect.")
            }
        })
        let runner = ListRunner(list: io, http: LibraryHTTP(body: Data(), fails: true))
        let track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "Track", artist: "Artist",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        await runner.send(.addTrack(track: track))
        await runner.send(.follow(follow: Follow(kind: .playlist, key: "p", name: "Playlist")))
        let libraryBytes = try XCTUnwrap(store.readBytes())
        let followBytes = await follows.load()
        let restored = MusicIndexFFI.LibraryModel()
        _ = try restored.update(event: .load(library: libraryBytes, follows: followBytes))
        XCTAssertEqual(restored.view(language: "en").singleTracks, [track])
        XCTAssertTrue(restored.isFollowed(kind: .playlist, key: "p"))
    }

    func testLibraryIOGivesNewEpisodesAfterBothSaves() async throws {
        let model = MusicIndexFFI.LibraryModel()
        let (effects, recorded) = AsyncStream<LibraryEffect>.makeStream()
        let io = LibraryIO(model: model, save: { recorded.yield($0) },
                           download: { recorded.yield(.download(tracks: $0)) })
        var feed = try PrivateFeedVector.parsed(0)
        feed.medium = "podcast"
        feed.items = [try XCTUnwrap(feed.items.first)]
        let source = PrivateFeedSource(url: feed.url, lastFetch: Date(timeIntervalSinceReferenceDate: 100))
        _ = try io.apply([
            .autoDownloadPodcasts(on: true, nowMs: 0, unixSecs: 978_307_300),
            .addPrivateFeed(feed: feed, source: source, releaseId: "show", trackIds: ["old"])
        ])
        let show = try XCTUnwrap(model.view(language: "en").releases.first)
        var episode = try XCTUnwrap(feed.items.first)
        episode.guid = "new-episode"
        episode.enclosure.url = "https://example.org/new.mp3"
        episode.pubDate = nil
        feed.items.append(episode)
        _ = try io.apply(.applyPrivateFeed(
            feedGuid: show.feedGuid, outcome: .init(source: source, feed: feed, error: nil, skipped: false),
            downloadedTrackKeys: [], trackIds: ["old", "new"]
        ))
        recorded.finish()

        let saved = try XCTUnwrap(model.view(language: "en").releases.first)
        let newest = try XCTUnwrap(saved.tracks.first { $0.itemGuid == "new-episode" })
        let observed = await effects.reduce(into: [LibraryEffect]()) { $0.append($1) }
        XCTAssertEqual(observed.count, 5)
        guard observed.count == 5,
              case .saveLibrary = observed[2], case .saveFollows = observed[3],
              case .download(let tracks) = observed[4] else {
            return XCTFail("Expected the download after both saves.")
        }
        XCTAssertEqual(tracks, [newest])
    }

    /// One launch made 44 Library views on 2026-12-31. The runner made 15 of them for a reader that discarded each view.
    func testChangesGiveOneSignalForAGroupAndMakeNoView() async throws {
        let list = CountedList()
        let runner = ListRunner(list: list, http: LibraryHTTP(body: Data(), fails: true))
        let changes = await runner.changes
        for _ in 0..<5 { await runner.send(0) }
        await runner.stop()
        var signals = 0
        for await _ in changes { signals += 1 }
        XCTAssertEqual(signals, 1, "docs/tasks/launch-cpu-task-001-library-views.md: keep one waiting signal in `changes`.")
        XCTAssertEqual(list.views, 0, "docs/tasks/launch-cpu-task-001-library-views.md: `changes` must not make a view.")
    }

    func testPerformGivesNoChangeSignal() async throws {
        let runner = ListRunner(list: CountedList(), http: LibraryHTTP(body: Data(), fails: true))
        var changes = await runner.changes.makeAsyncIterator()
        let first: Void? = await changes.next()
        XCTAssertNotNil(first, "The reader must get the changes from before its start.")
        await runner.perform([])
        await runner.stop()
        let next: Void? = await changes.next()
        XCTAssertNil(next, "docs/tasks/launch-cpu-task-001-library-views.md: the caller of `perform` already has the view.")
    }

    private static func read(_ runner: ListRunner<LibraryIO>) async throws -> LibraryView {
        let views = await runner.views
        await runner.send(.follow(follow: Follow(kind: .artistName, key: "artist-key", name: "Artist")))
        await runner.send(.readFollowedFeeds(nowMs: 1000, unixSecs: 10, refresh: false))
        defer { Task { await runner.send(.closed) } }
        return try await withThrowingTaskGroup(of: LibraryView.self) { group in
            group.addTask {
                for await view in views {
                    if view.followedFeedsReadAt != nil { return view }
                    if case .failed = view.followedFeedsState { return view }
                }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(for: .seconds(3))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }
}

/// Counts the views that the runner makes.
private final class CountedList: CrateList, @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var views: Int { lock.withLock { count } }

    func update(event: Int) -> [ListEffect] { [] }
    func view(language: String) -> Int { lock.withLock { count += 1; return count } }
    static func response(request: UInt64, status: UInt16, retryAfter: String?, body: Data, nowMs: UInt64,
                         unixSecs: Int64) -> Int { 0 }
    static func networkFailed(request: UInt64) -> Int { 0 }
    static func clock(nowMs: UInt64, unixSecs: Int64) -> Int { 0 }
    static func filter(_ filter: ListFilter) -> Int? { nil }
    static var closed: Int { -1 }
    static func isClosed(_ event: Int) -> Bool { event == -1 }
}

private actor LibraryHTTP: MusicIndexHTTP {
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.unsupportedURL)
    }

    let body: Data
    let fails: Bool
    private(set) var urls: [URL] = []
    init(body: Data, fails: Bool) { self.body = body; self.fails = fails }
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        urls.append(url)
        if fails { throw URLError(.notConnectedToInternet) }
        if url.path == "/v1/feeds/by-name" { return (200, nil, body) }
        let guid = url.lastPathComponent
        let feed = #"{"data":{"feed_guid":"\#(guid)","feed_url":"https://example.org/rss","title":"Release","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"tracks":[]},"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}"#
        return (200, nil, Data(feed.utf8))
    }
}

/// One live item of the feed `feed-1`, and an empty answer for each other list.
private struct LiveItemHTTP: MusicIndexHTTP {
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.unsupportedURL)
    }

    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        if url.path.hasSuffix("capabilities") { return (200, nil, Data(#"{"capabilities":[]}"#.utf8)) }
        let item = #"{"feed_guid":"feed-1","feed_title":"First","live_item_guid":"live-1","title":"Live","status":"live","confirming_relay":true,"in_now_view":true,"in_upcoming_view":false,"link_scheme_added":false,"enclosure_url":"https://example.org/live.mp3","enclosure_type":"audio/mpeg","alternate_enclosures":[],"live_values":[]}"#
        let rows = url.query?.contains("view=now") == true ? item : ""
        let body = #"{"data":[\#(rows)],"pagination":{"cursor":null,"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}"#
        return (200, nil, Data(body.utf8))
    }
}
