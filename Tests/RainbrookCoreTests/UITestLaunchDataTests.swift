import Foundation
import XCTest
import MusicIndexFFI
@testable import RainbrookCore

/// UI check task 003: the fixed data of the UI tests.
final class UITestLaunchDataTests: XCTestCase {
    @MainActor
    func testAnimatedCopyFixtureStoresBothSidesWithoutAnOriginal() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let domain = "test.animated-copy.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let covers = folder.appendingPathComponent("covers")
        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [],
                               libraryFile: folder.appendingPathComponent("library.json"),
                               coverFolder: covers, animatedCopy: true)

        let settings = NodeSettingsStore(defaults: defaults).read().settings
        XCTAssertEqual(settings.imageCache, "https://images.invalid/art")
        let cover = try XCTUnwrap(UITestLaunchData.animatedRelease.cover)
        var disk = CoverDiskCache(folder: covers)
        XCTAssertNil(disk.read(cover.url))
        for side in [192, 512] {
            let request = CoverRequest(cover: cover, side: side)
            let url = try XCTUnwrap(request.copy?.downloadURL(imageCache: settings.imageCache))
            XCTAssertEqual(disk.read(url, kind: .copy)?.data, UITestLaunchData.animatedWebP)
        }
    }

    func testNewItemsFixtureStoresAndOpensTwoRows() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let domain = "test.new-items.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let libraryFile = folder.appendingPathComponent("library.json")
        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [], libraryFile: libraryFile,
                               coverFolder: folder.appendingPathComponent("covers"), newItems: true)

        let model = MusicIndexFFI.LibraryModel()
        _ = try model.update(event: .load(library: Data(contentsOf: libraryFile),
                                         follows: Data(contentsOf: folder.appendingPathComponent("follows.json"))))
        let view = model.view(language: "en")
        XCTAssertEqual(view.follows.count, 1)
        let rows = view.lists.new.sections.flatMap(\.rows)
        XCTAssertEqual(view.lists.new.count, 2)
        XCTAssertEqual(view.lists.new.badgeLabel, "2 new items")
        let release = try XCTUnwrap(rows.first { $0.kind == .release })
        XCTAssertEqual(release.lines.map { RowLineText($0).visible }, ["Test Artist · Album · 3 tracks"])
        let track = try XCTUnwrap(rows.first { $0.kind == .track })
        XCTAssertEqual(track.lines.map { RowLineText($0).visible },
                       ["Test Artist · New track in Test Release With New Track"])
        let storedTrack = try XCTUnwrap(UITestLaunchData.newItemReleases.last?.tracks.first)
        XCTAssertEqual(BrowserRoute(pageOpen: track.pageOpen, title: track.title),
                       .release(feedGuid: storedTrack.feedGuid, title: track.title, trackGuid: storedTrack.trackGuid))
        let client = MusicIndexClient(http: UITestIndexHTTP(newItems: true),
                                      base: try XCTUnwrap(URL(string: UITestLaunchData.indexBase)), scene: await SceneActivity(isActive: true))
        let page = try await client.libraryPage(open: track.pageOpen, explicitItems: .showAll)
        XCTAssertEqual(page.rows.compactMap { $0.item?.trackGuid }, [storedTrack.trackGuid])
    }

    /// musicindex ADR 0180 R-CLIENT-3: a track of New shows its own artist, and a release with no artist shows the
    /// fallback.
    func testRowsOfNewShowTheTrackArtistAndTheUnknownArtist() throws {
        var releases = UITestLaunchData.newItemReleases
        releases[1].tracks[0].artist = "Guest Artist"
        let model = MusicIndexFFI.LibraryModel()
        _ = try model.update(event: .load(library: nil, follows: nil))
        var library: Data?
        for release in releases {
            for case .saveLibrary(let saved) in try model.update(event: .addRelease(release: release)) { library = saved }
        }
        var follows = try XCTUnwrap(JSONSerialization.jsonObject(
            with: UITestLaunchData.newItemsFollows(now: 1_800_000_000)) as? [String: Any])
        var newItems = try XCTUnwrap(follows["newItems"] as? [String: Any])
        var facts = try XCTUnwrap(newItems["releases"] as? [[String: Any]])
        facts[0]["artist"] = ""
        newItems["releases"] = facts
        follows["newItems"] = newItems
        _ = try model.update(event: .load(library: library, follows: JSONSerialization.data(withJSONObject: follows)))

        let rows = model.view(language: "en").lists.new.sections.flatMap(\.rows)
        let release = try XCTUnwrap(rows.first { $0.kind == .release }?.lines.first.map { RowLineText($0) })
        XCTAssertEqual(release.visible, "Unknown artist · Album · 3 tracks")
        XCTAssertEqual(release.parts.map(\.style), [.fallbackCredit, .plain, .plain])
        let track = try XCTUnwrap(rows.first { $0.kind == .track }?.lines.first.map { RowLineText($0) })
        XCTAssertEqual(track.visible, "Guest Artist · New track in Test Release With New Track")
        XCTAssertEqual(track.parts.map(\.style), [.plain, .plain])
    }

    func testArgumentIsRequiredForTheTestData() {
        XCTAssertTrue(UITestLaunchData.isRequested(["app", "-RainbrookUITestData"]))
        XCTAssertFalse(UITestLaunchData.isRequested(["app"]))
    }

    @MainActor
    func testLiveRemindersFixtureExposesPushAndAddsCedarSignal() async throws {
        let domain = "test.live-reminders.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        XCTAssertTrue(UITestLaunchData.isRequested(["app", UITestLaunchData.liveRemindersArgument]))
        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [], liveReminders: true)

        let base = try XCTUnwrap(URL(string: UITestLaunchData.indexBase))
        let stations = StationStore(defaults: defaults).read(baseURL: base).view(language: "en")
        XCTAssertEqual(stations.rows.map(\.name), [UITestLaunchData.stationName, "Cedar Signal",
                                                    UITestIndexHTTP.showTitle, UITestIndexHTTP.shortShowTitle,
                                                    UITestIndexHTTP.quietShowTitle])
        XCTAssertEqual(stations.rows[1].kind, .feed(group: .music, feedGuid: UITestIndexHTTP.cedarFeedGuid))

        let http = UITestIndexHTTP(liveReminders: true)
        let node = NodeSettingsModel(http: http, defaults: defaults)
        XCTAssertNil(node.services.push)
        await node.refreshAtStart()
        XCTAssertEqual(node.services.push, "https://push.invalid")

        let services = base.appending(path: ".well-known/musicindex.json")
        XCTAssertNil(UITestIndexHTTP.answer(services))
    }

    /// musicindex ADR 0140 R-STATION-5: the fixture has a row for each state line of the crate.
    func testLiveRemindersFixtureGivesEachStationState() throws {
        let domain = "test.station-states.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [], liveReminders: true)
        let base = try XCTUnwrap(URL(string: UITestLaunchData.indexBase))
        let now = Date(timeIntervalSince1970: 1_798_300_000)
        let list = StationStore(defaults: defaults).read(baseURL: base)
        let opened = list.update(event: .open(nowMs: 0, unixSecs: Int64(now.timeIntervalSince1970)))
        XCTAssertEqual(list.view(language: "en").rows.map(\.rowState), [.stream, nil, nil, nil, nil])
        for case .send(let request, let path, nil) in opened.effects {
            let answer = try XCTUnwrap(UITestIndexHTTP.answer(try XCTUnwrap(URL(string: path)), liveReminders: true, now: now))
            _ = list.update(event: .response(request: request, status: UInt16(answer.status), retryAfter: nil,
                                             body: Data(answer.body.utf8), nowMs: 10))
        }
        XCTAssertEqual(list.view(language: "en").rows.map(\.rowState),
                       [.stream, .liveNow, .liveNow, .next(startUnix: 1_798_302_400), .offAir])
    }

    func testLiveRemindersFixtureGivesFiveRowsWithLocalStartTimes() throws {
        let base = try XCTUnwrap(URL(string: UITestLaunchData.indexBase))
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-27T01:20:00Z"))
        let zone = try XCTUnwrap(TimeZone(identifier: "America/Montreal"))
        let list = LiveTabList(baseUrl: base.absoluteString)
        let seconds = Int64(now.timeIntervalSince1970)
        _ = list.update(event: .appResumed(nowMs: 100, unixSecs: seconds))
        let effects = list.update(event: .open(feeds: [], nowMs: 100, unixSecs: seconds))
        for case .send(let request, let path, nil) in effects {
            let url = try XCTUnwrap(URL(string: path))
            guard url.path.hasSuffix("/v1/live-items") else { continue }
            XCTAssertNil(UITestIndexHTTP.answer(url))
            let answer = try XCTUnwrap(UITestIndexHTTP.answer(url, liveReminders: true, now: now, timeZone: zone))
            _ = list.update(event: .response(request: request, status: UInt16(answer.status), retryAfter: nil,
                                             body: Data(answer.body.utf8), nowMs: 110))
        }
        let view = list.view(language: "en").music
        XCTAssertEqual(view.liveNow.map(\.title), ["Needle & Pine", "Side Street Stereo"])
        XCTAssertEqual(view.liveNow.map(\.feedTitle), ["Cedar Signal", "Juniper Room Radio"])
        XCTAssertTrue(view.liveNow.allSatisfy(\.canPlay))
        XCTAssertEqual(view.startingSoon.map(\.title), ["Homegrown Hits", "The Sunday Groove", "Midnight on Vinyl"])
        XCTAssertEqual(view.startingSoon.map(\.feedTitle), ["Homegrown Hits Radio", "Maple Loft Radio", "North Window FM"])
        let starts = ["2026-12-27T02:00:00Z", "2026-12-27T23:00:00Z", "2027-01-02T02:00:00Z"]
        XCTAssertEqual(view.startingSoon.compactMap(\.scheduledStart), try starts.map {
            Int64(try XCTUnwrap(ISO8601DateFormatter().date(from: $0)).timeIntervalSince1970)
        })
        let podcasts = list.view(language: "en").podcasts
        XCTAssertEqual(podcasts.liveNow.map(\.feedGuid), [UITestIndexHTTP.showGuid])
        XCTAssertTrue(podcasts.liveNow.allSatisfy(\.canPlay))
        // With no saved filter, the crate hides the explicit row of the fixture (musicindex ADR 0164).
        XCTAssertEqual(podcasts.startingSoon.map(\.title), ["Weekly Livestream"])
        XCTAssertTrue((podcasts.liveNow + podcasts.startingSoon).allSatisfy { $0.group == .podcast })
    }

    func testStateIdentifierNamesEachValueThatChangesTheAudit() {
        XCTAssertEqual(
            UITestLaunchData.expectedStateIdentifier,
            "rainbrook-ui-test-state size=UICTContentSizeCategoryL appearance=light reduceTransparency=off"
        )
        XCTAssertNotEqual(
            UITestLaunchData.stateIdentifier(contentSize: "UICTContentSizeCategoryL", dark: false, reduceTransparency: true),
            UITestLaunchData.expectedStateIdentifier
        )
        XCTAssertNotEqual(
            UITestLaunchData.stateIdentifier(contentSize: "UICTContentSizeCategoryL", dark: true, reduceTransparency: false),
            UITestLaunchData.expectedStateIdentifier
        )
    }

    func testResetRemovesStoredDataAndStoresOneTestStation() throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("Rainbrook"), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: folder.appendingPathComponent("Rainbrook/library.json"))
        let store = StationStore(defaults: defaults)
        let saved = store.read(baseURL: URL(string: defaultNode())!)
        _ = saved.update(event: .addTyped(id: "live", name: "Saved Live Station", stream: "https://radio.example.org/live",
                                          alternateStream: "", trackInfo: ""))
        store.save(saved)
        defaults.set(true, forKey: "rainbrook.someSetting")

        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [folder])

        XCTAssertNil(defaults.object(forKey: "rainbrook.someSetting"))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
        let view = store.read(baseURL: URL(string: defaultNode())!).view(language: "en")
        XCTAssertEqual(view.rows.map(\.name), ["Test Station"])
        XCTAssertEqual(view.selected, UITestLaunchData.stationID)
        XCTAssertTrue(UITestLaunchData.stationStream.contains(".invalid/"), "The test station must not be a live station.")
    }

    /// Tile task 001: the test data has a release with a wide cover and one with a tall cover, with the covers in the
    /// cover cache, and **Releases** shows tiles.
    func testResetStoresReleasesWithWideAndTallCovers() throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let libraryFile = folder.appendingPathComponent("Rainbrook/library.json")
        let coverFolder = folder.appendingPathComponent("Covers", isDirectory: true)

        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [], libraryFile: libraryFile,
                               coverFolder: coverFolder)

        let library = String(decoding: try Data(contentsOf: libraryFile), as: UTF8.self)
        XCTAssertTrue(library.contains("Wide Cover") && library.contains("Tall Cover"))
        XCTAssertTrue(library.contains(UITestLaunchData.wideCover.absoluteString))
        var cache = CoverDiskCache(folder: coverFolder)
        let wide = try XCTUnwrap(cache.read(UITestLaunchData.wideCover)).data
        let tall = try XCTUnwrap(cache.read(UITestLaunchData.tallCover)).data
        XCTAssertEqual(Self.bitmapSize(wide), [600, 200])
        XCTAssertEqual(Self.bitmapSize(tall), [200, 600])
        XCTAssertEqual(ListPreferences(defaults: defaults).view(for: .releases), .tiles)
        // ADR 0058 item 35: the private release has 8 tracks, so its page has Reverse.
        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: UITestLaunchData.indexBase)
        _ = try model.update(event: .load(library: try Data(contentsOf: libraryFile), follows: nil))
        let stored = try XCTUnwrap(model.view(language: "en").releases.first { $0.title == UITestLaunchData.privateReleaseTitle })
        XCTAssertTrue(stored.isPrivate)
        let feed = LibrarySource.privateFeed(StoredPrivateFeedSource(url: "https://private.invalid/feed.xml"))
        XCTAssertEqual(stored.librarySource, feed,
                       "ADR 0045 item 18: write the source as the crate does, so More shows Copy RSS URL.")
        XCTAssertEqual(stored.tracks.first?.librarySource, feed)
        XCTAssertEqual(stored.tracks.count, 8)
        XCTAssertNotNil(TrackSection(kind: .release, count: stored.tracks.count).reverseItem(reversed: false))
    }

    func testResetStoresTheTestPlaylistInTrackOrder() throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = PersonalPlaylistStore(fileURL: folder.appendingPathComponent("Rainbrook/playlists.json"), empty: Data())

        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [folder], playlistStore: store)

        let model = MusicIndexFFI.PlaylistsModel()
        _ = try model.update(event: .load(json: try XCTUnwrap(store.readBytes())))
        let playlists = model.view().playlists
        XCTAssertEqual(playlists.map(\.name), ["Second Playlist", "Test Playlist"])
        XCTAssertEqual(playlists.last?.entries.map(\.track.title), ["Private Track 1", "Private Track 2", "Private Track 3"])
    }

    func testResetStoresTheTestPodcasts() throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let libraryFile = folder.appendingPathComponent("Rainbrook/library.json")
        let coverFolder = folder.appendingPathComponent("Covers", isDirectory: true)

        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [folder], libraryFile: libraryFile,
                               coverFolder: coverFolder, podcasts: true)

        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: UITestLaunchData.indexBase)
        _ = try model.update(event: .load(library: try Data(contentsOf: libraryFile), follows: nil))
        let view = model.view(language: "en")
        let shows = view.lists.podcasts.shows
        XCTAssertEqual(shows.map(\.title), ["Alpha Test Show", "Beta Test Show"])
        XCTAssertEqual(shows.map(\.isSavedShow), [true, false])
        XCTAssertEqual(shows.map(\.artist), ["Test Host", "Test Host"])
        let episodes = view.lists.podcasts.episodes
        XCTAssertEqual(episodes.map(\.title), ["Alpha Episode New", "Beta Episode Middle", "Alpha Episode Old"])
        XCTAssertEqual(episodes.map(\.group), [.podcast, .podcast, .podcast])
        let dates = ISO8601DateFormatter()
        XCTAssertEqual(episodes.map { $0.pubDate.map { dates.string(from: Date(timeIntervalSince1970: Double($0))) } },
                       ["2026-06-01T12:00:00Z", "2026-03-01T12:00:00Z", "2026-01-01T12:00:00Z"])
        XCTAssertEqual(episodes.map { $0.audioURL.host }, Array(repeating: "private.invalid", count: 3))
        let alpha = try XCTUnwrap(shows.first)
        XCTAssertEqual(model.showEpisodes(feedGuid: alpha.feedGuid).map(\.title), ["Alpha Episode New", "Alpha Episode Old"])
    }

    func testArtistDownloadsOpenFromTheLibraryWithTwoReleases() async throws {
        let domain = "UITestLaunchDataTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        defer { defaults.removePersistentDomain(forName: domain) }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(domain, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let libraryFile = folder.appendingPathComponent("library.json")
        let store = DownloadStore(folder: folder.appendingPathComponent("Downloads"))
        let base = UITestLaunchData.indexBase
        UITestLaunchData.reset(defaults: defaults, domain: domain, folders: [folder], libraryFile: libraryFile,
                               coverFolder: folder.appendingPathComponent("Covers"), artistDownloadStore: store)

        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: base)
        _ = try model.update(event: .load(library: Data(contentsOf: libraryFile), follows: nil))
        let library = model.view(language: "en")
        let artist = try XCTUnwrap(library.lists.artists.first { $0.title == "Test Artist" })
        guard case .artistName(let key, _, _)? = artist.browserRoute else {
            return XCTFail("The Library has no route to the test artist.")
        }

        let http = UITestIndexHTTP(artistDownloads: true)
        let client = MusicIndexClient(http: http, base: URL(string: base)!, scene: await SceneActivity(isActive: true))
        let options = await client.openNodeOptions()?.options
        XCTAssertEqual(options?.artistNewest, true)
        let list = RecentFeedsList(baseUrl: base)
        let query = RecentFeedsQuery(artistKey: key, medium: "music", limit: nil)
        for case .send(let request, let url, _) in list.update(event: .open(query: query)) {
            let answer = try await http.get(URL(string: url)!)
            _ = list.update(event: .response(request: request, status: UInt16(answer.status), retryAfter: nil,
                                             body: answer.body, nowMs: 0))
        }
        XCTAssertEqual(list.view(language: "en").rows.map(\.title), ["Wide Cover", "Tall Cover"])
        let stored = store.downloadedTrackGuids()
        let page = artistPageDownloads(releaseGuids: list.view(language: "en").rows.map(\.feedGuid), releases: library.releases,
                                       playBlock: { _ in nil }) {
            stored.contains($0) ? .downloaded : .inLibrary
        }
        XCTAssertEqual(page.trackCount, 2)
        XCTAssertTrue(page.downloads.complete)
        XCTAssertEqual(page.downloads.states.map(\.state), [.downloaded, .inLibrary])
    }

    private static func bitmapSize(_ data: Data) -> [Int] {
        let bytes = [UInt8](data)
        guard bytes.count > 26, bytes[0] == 0x42, bytes[1] == 0x4D else { return [] }
        func read32(_ offset: Int) -> Int { (0..<4).reduce(0) { $0 | Int(bytes[offset + $1]) << (8 * $1) } }
        guard read32(2) == bytes.count else { return [] }
        return [read32(18), read32(22)]
    }
}
