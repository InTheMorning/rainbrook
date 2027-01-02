import Foundation
import MusicIndexFFI
#if os(iOS)
import ImageIO
import UniformTypeIdentifiers
#endif

/// The fixed data of the UI tests (UI check task 003). With the launch argument, a debug build removes the stored
/// data of the app and stores one test station, so each device and each run shows the same screens.
///
/// The station uses the reserved `.invalid` host (RFC 2606), so it does not reach a live station.
public enum UITestLaunchData {
    /// The launch argument that the UI tests give.
    public static let argument = "-RainbrookUITestData"
    public static let stationID = "a1a1a1a1-0000-4000-8000-000000000001"
    public static let stationName = "Test Station"
    public static let stationStream = "https://test-station.invalid/stream"
    /// The index address of the UI tests. Each index read fails in the same way on each machine, so the screens
    /// do not depend on the index. The UI tests give it with `-rainbrook.musicIndexAPIBase`
    /// (`MusicIndexClient.baseArgumentKey`).
    public static let indexBase = "https://index.invalid"

    /// Tile task 001: the covers of the test releases. The host is reserved, so only the cover cache gives them.
    public static let wideCover = URL(string: "https://covers.invalid/wide.bmp")!
    public static let tallCover = URL(string: "https://covers.invalid/tall.bmp")!

    public static let animatedCoverArgument = "-RainbrookUITestAnimatedCover"
    public static let animatedCopyArgument = "-RainbrookUITestAnimatedCopy"
    static let animatedWebP = Data(base64Encoded:
        "UklGRoQAAABXRUJQVlA4WAoAAAACAAAAPwAAPwAAQU5JTQYAAAAAAAAAAABBTk1GKAAAAAAAAAAAAD8AAD8AAPoAAAJWUDhMDwAAAC8/wA8ABxD9j/4HIqL/AQBBTk1GKAAAAAAAAAAAAD8AAD8AAF4BAABWUDhMDwAAAC8/wA8AB9D/iP4HIqL/AQA="
    )!
    public static let animatedCover = URL(string: "https://covers.invalid/animated.gif")!

    /// The title of the test release with no cover.
    public static let rowPartnerTitle = "No Cover"
    /// Tile task 001: one release with a wide cover and one with a tall cover. A tile must keep the column width
    /// and a square cover for each.
    public static var releases: [LibraryRelease] {
        [
            LibraryRelease(group: .music, feedGuid: "a1a1a1a1-0000-4000-8000-000000000101", title: "Wide Cover", artist: "Test Artist",
                           typeWord: "Album", artworkURL: wideCover, tracks: []),
            LibraryRelease(group: .music, feedGuid: "a1a1a1a1-0000-4000-8000-000000000102", title: "Tall Cover", artist: "Test Artist",
                           typeWord: "Album", artworkURL: tallCover, tracks: []),
            // A third music release with no cover. The private release has a taller tile, and this release puts a
            // tile of a different height in its row. Thus the UI test can examine the top position of the tiles.
            LibraryRelease(group: .music, feedGuid: "a1a1a1a1-0000-4000-8000-000000000103", title: rowPartnerTitle,
                           artist: "Test Artist", typeWord: "Album", tracks: []),
        ]
    }

    /// Track tile task 001: a track with a cover, alone in the Library. With the private tracks, Library **Tracks**
    /// shows a tile with a cover and tiles with the lock.
    public static let trackTitle = "Test Track"
    public static var track: LibraryTrack {
        LibraryTrack(group: .music, feedGuid: "a1a1a1a1-0000-4000-8000-000000000104",
                     trackGuid: "a1a1a1a1-0000-4000-8000-000000000701", title: trackTitle, artist: "Test Artist",
                     releaseTitle: "Wide Cover", typeWord: "Track", durationSeconds: 225, artworkURL: wideCover,
                     audioURL: URL(string: "https://test-track.invalid/track.mp3")!, medium: "music")
    }

    /// With `argument`, this launch argument adds the test playlist.
    public static let playlistArgument = "-RainbrookUITestPlaylist"

    public static let podcastsArgument = "-RainbrookUITestPodcasts"

    public static let artistDownloadsArgument = "-RainbrookUITestArtistDownloads"

    static var artistReleases: [LibraryRelease] {
        releases.prefix(2).enumerated().map { index, release in
            var release = release
            var item = track
            item.feedGuid = release.feedGuid
            item.trackGuid = "a1a1a1a1-0000-4000-8000-00000000070\(index + 2)"
            item.releaseTitle = release.title
            item.artworkUrl = release.artworkUrl
            release.tracks = [item]
            release.trackCount = 1
            release.artistInputs = .init(releaseArtist: release.artist, releaseArtistSource: "itunes_author", publishers: [])
            return release
        }
    }

    /// With `argument`, this launch argument adds `explicitRelease` to the Library. With `podcastsArgument`, it also
    /// adds an explicit episode. The setting **Show explicit content** is off, because the test data has no settings.
    public static let explicitTrackArgument = "-RainbrookUITestExplicitTrack"
    /// A release with an explicit track between two other tracks (musicindex ADR 0164 R-EXPLICIT-3 item 8).
    static var explicitRelease: LibraryRelease {
        let guid = "a1a1a1a1-0000-4000-8000-000000000106"
        let title = "One Explicit Track"
        let tracks = ["Clean Track 1", "Explicit Track 2", "Clean Track 3"].enumerated().map { index, name in
            var track = LibraryTrack(group: .music, feedGuid: guid, trackGuid: "a1a1a1a1-0000-4000-8000-00000000072\(index)",
                                     title: name, artist: "Test Artist", releaseTitle: title, typeWord: "Album",
                                     durationSeconds: 225, artworkURL: wideCover,
                                     audioURL: URL(string: "https://test-track.invalid/track-\(index).mp3")!, medium: "music")
            track.isExplicit = index == 1
            return track
        }
        return LibraryRelease(group: .music, feedGuid: guid, title: title, artist: "Test Artist", typeWord: "Album",
                              artworkURL: wideCover, tracks: tracks, releaseKind: "album", trackCount: tracks.count)
    }

    /// With `argument`, a refresh replaces each track of `privateRelease` (`UITestPrivateFeedHTTP`).
    public static let privateFeedUpdateArgument = "-RainbrookUITestPrivateFeedUpdate"

    public static let newItemsArgument = "-RainbrookUITestNewItems"
    static let newArtist = "Test Artist"
    static let newArtistKey = "test artist"

    static var newItemReleases: [LibraryRelease] {
        [("New Test Album", 3), ("Test Release With New Track", 1)].enumerated().map { index, release in
            let (title, count) = release
            let guid = "a1a1a1a1-0000-4000-8000-00000000080\(index)"
            let tracks = (1...count).map { number in
                LibraryTrack(group: .music, feedGuid: guid,
                             trackGuid: "a1a1a1a1-0000-4000-8000-00000000081\(index * 3 + number)",
                             title: index == 0 ? "Album Track \(number)" : "New Test Track",
                             artist: newArtist, releaseTitle: title, typeWord: "Album", durationSeconds: 225,
                             artworkURL: wideCover, audioURL: URL(string: "https://test-track.invalid/track.mp3")!,
                             medium: "music")
            }
            return LibraryRelease(group: .music, feedGuid: guid, title: title, artist: newArtist,
                                  typeWord: "Album", artworkURL: wideCover, tracks: tracks, releaseKind: "album", trackCount: count)
        }
    }

    static func newItemsFollows(now: Int64) throws -> Data {
        let releases = newItemReleases
        let source = ["kind": "artistName", "key": newArtistKey]
        let tracks: [[String: Any]] = releases.enumerated().flatMap { index, release in
            release.tracks.map { track in
                ["trackGuid": track.trackGuid, "feedGuid": release.feedGuid, "foundAt": now,
                 "playedMs": 0, "durationSecs": 225, "title": track.title,
                 "sources": [source], "releaseIsNew": index == 0, "added": true]
            }
        }
        let releaseFacts: [[String: Any]] = releases.map { release in
            ["feedGuid": release.feedGuid, "title": release.title, "artist": newArtist,
             "releaseKind": "album", "trackCount": release.tracks.count, "imageUrl": wideCover.absoluteString]
        }
        let known: [String: Any] = [
            "feeds": releases.map(\.feedGuid), "tracks": releases.flatMap(\.tracks).map(\.trackGuid),
            "updatedAt": Dictionary(uniqueKeysWithValues: releases.map { ($0.feedGuid, 0) }), "fullReadAt": now,
        ]
        let follow: [String: Any] = ["kind": "artistName", "key": newArtistKey, "name": newArtist, "knownGuids": known]
        return try JSONSerialization.data(withJSONObject: [
            "follows": [follow], "newItems": ["tracks": tracks, "releases": releaseFacts],
        ])
    }

    /// With `explicitEpisode`, the show in the Library has an explicit episode between its two other episodes.
    private static func podcastEvents(explicitEpisode: Bool) -> [LibraryEvent] {
        let alpha = "a1a1a1a1-0000-4000-8000-000000000601"
        let beta = "a1a1a1a1-0000-4000-8000-000000000602"
        let alphaTitle = "Alpha Test Show"
        let host = "Test Host"
        let dates = ISO8601DateFormatter()

        func episode(_ title: String, show: String, feed: String, guid: String, date: String) -> LibraryTrack {
            var track = LibraryTrack(
                group: .podcast, feedGuid: feed, trackGuid: guid, title: title, artist: host, releaseTitle: show,
                typeWord: "Episode", durationSeconds: 6130,
                audioURL: URL(string: "https://private.invalid/\(guid).mp3")!
            )
            track.pubDate = dates.date(from: "\(date)T12:00:00Z").map { Int64($0.timeIntervalSince1970) }
            return track
        }

        let old = episode("Alpha Episode Old", show: alphaTitle, feed: alpha,
                          guid: "a1a1a1a1-0000-4000-8000-000000000611", date: "2026-01-01")
        let new = episode("Alpha Episode New", show: alphaTitle, feed: alpha,
                          guid: "a1a1a1a1-0000-4000-8000-000000000612", date: "2026-06-01")
        let middle = episode("Beta Episode Middle", show: "Beta Test Show", feed: beta,
                             guid: "a1a1a1a1-0000-4000-8000-000000000613", date: "2026-03-01")
        var explicit = episode("Explicit Episode", show: alphaTitle, feed: alpha,
                               guid: "a1a1a1a1-0000-4000-8000-000000000614", date: "2026-04-01")
        explicit.isExplicit = true
        return [
            .addRelease(release: LibraryRelease(group: .podcast, feedGuid: alpha, title: alphaTitle, artist: host,
                                                typeWord: "Show",
                                                tracks: explicitEpisode ? [old, explicit, new] : [old, new])),
            .addTrack(track: middle),
        ]
    }

    /// The launch argument that adds `manyReleases` to the Library, so **Releases** has more than one screen of tiles.
    /// It needs `argument` too.
    public static let manyReleasesArgument = "-RainbrookUITestManyReleases"
    /// 21 releases with no cover. With the four other releases, the Library has 25, so the last row of tiles has one
    /// tile.
    public static var manyReleases: [LibraryRelease] {
        (1...21).map { number in
            let digits = number < 10 ? "0\(number)" : "\(number)"
            return LibraryRelease(group: .music, feedGuid: "a1a1a1a1-0000-4000-8000-0000000004\(digits)",
                                  title: "Library Release \(digits)", artist: "Test Artist", typeWord: "Album", tracks: [])
        }
    }

    /// ADR 0058 item 35: a private release with 8 tracks, so its page has Reverse in **More**. The source marks it as a
    /// private feed, and the `private:` key keeps it from each index read (ADR 0045 item 7).
    public static let privateReleaseTitle = "Private Test Release"
    public static var privateRelease: LibraryRelease {
        let guid = "private:a1a1a1a1-0000-4000-8000-000000000301"
        let source = #"{"privateFeed":{"_0":{"url":"https://private.invalid/feed.xml"}}}"#
        let tracks = (1...8).map { number in
            LibraryTrack(group: .music, feedGuid: guid, trackGuid: "private:a1a1a1a1-0000-4000-8000-00000000031\(number)",
                         title: "Private Track \(number)", artist: "Test Artist", releaseTitle: privateReleaseTitle,
                         typeWord: "Album", durationSeconds: 60,
                         audioURL: URL(string: "https://private.invalid/track-\(number).mp3")!, source: source,
                         medium: "music")
        }
        return LibraryRelease(group: .music, feedGuid: guid, title: privateReleaseTitle, artist: "Test Artist", typeWord: "Album",
                              tracks: tracks, source: source)
    }

    /// The start of the identifier that the app gives its window with the test data. The UI test reads the device
    /// state from it.
    public static let stateIdentifierPrefix = "rainbrook-ui-test-state"

    /// The device state that the audit baseline needs: the text size L, Light Mode and no Reduce Transparency.
    public static let expectedStateIdentifier = stateIdentifier(
        contentSize: "UICTContentSizeCategoryL", dark: false, reduceTransparency: false
    )

    /// The window identifier that tells the UI test the device state that the app reads. The audit results change
    /// with each of these values, so the UI test stops when one is not the expected value (UI check task 003).
    public static func stateIdentifier(contentSize: String, dark: Bool, reduceTransparency: Bool) -> String {
        "\(stateIdentifierPrefix) size=\(contentSize) appearance=\(dark ? "dark" : "light") "
            + "reduceTransparency=\(reduceTransparency ? "on" : "off")"
    }

    /// The launch argument that makes the index a node with no group `podcast` (`UITestIndexHTTP.noPodcasts`). It
    /// needs `argument` too.
    public static let noPodcastsArgument = "-RainbrookUITestNoPodcasts"

    public static let liveRemindersArgument = "-RainbrookUITestLiveReminders"

    public static let singlesArgument = "-RainbrookUITestSingles"

    /// The launch argument that makes the index give the newest releases (`UITestIndexHTTP.browseReleases`). It needs
    /// `argument` too.
    public static let browseReleasesArgument = "-RainbrookUITestBrowseReleases"

    /// Tells if the launch arguments ask for the test data.
    public static func isRequested(_ arguments: [String]) -> Bool {
        arguments.contains(argument) || arguments.contains(liveRemindersArgument)
    }

    /// Removes the stored settings of `domain` and the contents of `folders`, then stores the one test station as
    /// the selected station. The folders stay, so each store can write into them again.
    ///
    /// With `libraryFile` and `coverFolder`, it also stores the test releases, their covers in the cover cache, and
    /// the tiles view of **Releases** (tile task 001). With `manyReleases`, it also stores `Self.manyReleases`.
    public static func reset(defaults: UserDefaults, domain: String, folders: [URL], libraryFile: URL? = nil,
                             coverFolder: URL? = nil, manyReleases: Bool = false, playlistStore: PersonalPlaylistStore? = nil,
                             podcasts: Bool = false, artistDownloadStore: DownloadStore? = nil, newItems: Bool = false,
                             animatedCover: Bool = false, animatedCopy: Bool = false, singles: Bool = false,
                             explicitTrack: Bool = false, liveReminders: Bool = false, queueState: UITestQueueState? = nil, queueFile: URL? = nil,
                             fileManager: FileManager = .default) {
        defaults.removePersistentDomain(forName: domain)
        for folder in folders {
            let contents = (try? fileManager.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
            for item in contents { try? fileManager.removeItem(at: item) }
        }
        let store = StationStore(defaults: defaults)
        let base = liveReminders ? indexBase : defaultNode()
        let list = store.read(baseURL: URL(string: base)!)
        _ = list.update(event: .addTyped(
            id: stationID, name: stationName, stream: stationStream, alternateStream: "", trackInfo: ""
        ))
        if liveReminders {
            _ = list.update(event: .addFeed(
                id: "cedar-signal", feedGuid: UITestIndexHTTP.cedarFeedGuid, group: .music,
                liveItemGuid: UITestIndexHTTP.cedarItemGuid, title: UITestIndexHTTP.cedarTitle, imageUrl: nil
            ))
            _ = list.update(event: .addFeed(
                id: "test-show", feedGuid: UITestIndexHTTP.showGuid, group: .podcast,
                liveItemGuid: UITestIndexHTTP.showLiveItemGuid, title: UITestIndexHTTP.showTitle, imageUrl: nil
            ))
            // The feed has a live item with a later start.
            _ = list.update(event: .addFeed(
                id: "short-show", feedGuid: UITestIndexHTTP.shortShowGuid, group: .podcast,
                liveItemGuid: "none", title: UITestIndexHTTP.shortShowTitle, imageUrl: nil
            ))
            // The feed has no live item, so the station is off air.
            _ = list.update(event: .addFeed(
                id: "quiet-show", feedGuid: UITestIndexHTTP.quietShowGuid, group: .podcast,
                liveItemGuid: "none", title: UITestIndexHTTP.quietShowTitle, imageUrl: nil
            ))
            let nodeStore = NodeSettingsStore(defaults: defaults)
            var snapshot = nodeStore.read()
            snapshot.settings.address = indexBase
            nodeStore.write(snapshot)
        }
        _ = list.update(event: .select(id: stationID))
        store.save(list)
        if let libraryFile, let coverFolder {
            storeReleases(libraryFile: libraryFile, coverFolder: coverFolder, manyReleases: manyReleases, podcasts: podcasts,
                          artistDownloads: artistDownloadStore != nil, newItems: newItems, animatedCover: animatedCover,
                          animatedCopy: animatedCopy, explicitTrack: explicitTrack, liveReminders: liveReminders, queueState: queueState,
                          defaults: defaults, fileManager: fileManager)
            if singles {
                var cache = CoverDiskCache(folder: coverFolder)
                UITestSingles.storeCovers(in: &cache)
            }
            if newItems, let bytes = try? newItemsFollows(now: Int64(Date().timeIntervalSince1970)) {
                try? bytes.write(to: libraryFile.deletingLastPathComponent().appendingPathComponent("follows.json"))
            }
        }
        if let playlistStore {
            storePlaylist(in: playlistStore)
        }
        if let queueState, let queueFile {
            try? fileManager.createDirectory(at: queueFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? queueState.queue.toJson().write(to: queueFile)
        }
        if let artistDownloadStore, let track = artistReleases.first?.tracks.first {
            let file = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? fileManager.removeItem(at: file) }
            if let job = try? downloadJob(track: track) {
                try? Data().write(to: file)
                _ = try? artistDownloadStore.store(file, job: job)
            }
        }
    }

    private static func storePlaylist(in store: PersonalPlaylistStore) {
        let model = MusicIndexFFI.PlaylistsModel()
        let entries = privateRelease.tracks.prefix(3).map {
            PersonalPlaylistEntry(id: $0.trackGuid, track: $0)
        }
        // The second playlist is older, so it is the right tile.
        let events: [PlaylistsEvent] = [
            .create(id: "a1a1a1a1-0000-4000-8000-000000000502", name: "Second Playlist", entries: [], nowMs: 1_700_000_000_000),
            .create(id: "a1a1a1a1-0000-4000-8000-000000000501", name: "Test Playlist", entries: entries, nowMs: 1_800_000_000_000),
        ]
        for event in events {
            for case .savePlaylists(let bytes) in (try? model.update(event: event)) ?? [] {
                try? store.writeBytes(bytes)
            }
        }
    }

    private static func storeReleases(libraryFile: URL, coverFolder: URL, manyReleases: Bool, podcasts: Bool,
                                      artistDownloads: Bool, newItems: Bool, animatedCover: Bool, animatedCopy: Bool,
                                      explicitTrack: Bool, liveReminders: Bool,
                                      queueState: UITestQueueState?,
                                      defaults: UserDefaults, fileManager: FileManager) {
        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: indexBase)
        _ = try? model.update(event: .load(library: nil, follows: nil))
        var bytes: Data?
        let musicReleases = artistDownloads ? artistReleases + releases.dropFirst(2) : releases
        let releases = musicReleases + [privateRelease] + (manyReleases ? Self.manyReleases : [])
        #if os(iOS)
        let gif = animatedCover ? animatedGIF() : nil
        #else
        let gif: Data? = nil
        #endif
        let coverReleases = gif != nil || animatedCopy ? releases + [animatedRelease] : releases
        let events = queueState?.releases.map { LibraryEvent.addRelease(release: $0) } ?? coverReleases.map { LibraryEvent.addRelease(release: $0) } + [.addTrack(track: track)]
            + (podcasts ? podcastEvents(explicitEpisode: explicitTrack) : [])
            + (explicitTrack ? [.addRelease(release: explicitRelease)] : [])
            + (liveReminders ? [.addRelease(release: LibraryRelease(
                group: .podcast, feedGuid: UITestIndexHTTP.showGuid, title: UITestIndexHTTP.showTitle, artist: "Test Host",
                typeWord: "Show", tracks: []))] : [])
            + (newItems ? newItemReleases.map { .addRelease(release: $0) } : [])
        for event in events {
            for effect in (try? model.update(event: event)) ?? [] {
                if case .saveLibrary(let saved) = effect { bytes = saved }
            }
        }
        if let bytes {
            try? fileManager.createDirectory(at: libraryFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? bytes.write(to: libraryFile)
        }
        try? fileManager.createDirectory(at: coverFolder, withIntermediateDirectories: true)
        var cache = CoverDiskCache(folder: coverFolder)
        cache.write(bitmap(width: 600, height: 200), for: wideCover, etag: nil, lastModified: nil, checkedAt: Date())
        cache.write(bitmap(width: 200, height: 600), for: tallCover, etag: nil, lastModified: nil, checkedAt: Date())
        if animatedCopy {
            let base = "https://images.invalid/art"
            let store = NodeSettingsStore(defaults: defaults)
            var snapshot = store.read()
            snapshot.settings.imageCache = base
            store.write(snapshot)
            let cover = Cover(Self.animatedCover.absoluteString, source: .index)
            if let cover {
                for side in [192, 512] {
                    if let url = CoverRequest(cover: cover, side: side).copy?.downloadURL(imageCache: base) {
                        cache.write(animatedWebP, for: url, etag: nil, lastModified: nil, checkedAt: Date(), kind: .copy)
                    }
                }
            }
        } else if let gif {
            cache.write(gif, for: Self.animatedCover, etag: nil, lastModified: nil, checkedAt: Date())
        }
        ListPreferences(defaults: defaults).setView(.tiles, for: .releases)
    }

    static var animatedRelease: LibraryRelease {
        let id = "a1a1a1a1-0000-4000-8000-000000000105"
        let track = LibraryTrack(group: .music, feedGuid: id, trackGuid: "a1a1a1a1-0000-4000-8000-000000000705",
                                 title: "Animated Track", artist: "Test Artist", releaseTitle: "Animated Cover",
                                 typeWord: "Track", durationSeconds: 225, artworkURL: animatedCover,
                                 audioURL: URL(string: "https://test-track.invalid/track.mp3")!, medium: "music")
        return LibraryRelease(group: .music, feedGuid: id, title: "Animated Cover", artist: "Test Artist",
                              typeWord: "Album", artworkURL: animatedCover, tracks: [track],
                              releaseKind: "album", trackCount: 1)
    }

    #if os(iOS)
    private static func animatedGIF() -> Data? {
        let bytes = NSMutableData()
        guard let gif = CGImageDestinationCreateWithData(bytes, UTType.gif.identifier as CFString, 2, nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let global = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]]
        let frame = [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.25]]
        CGImageDestinationSetProperties(gif, global as CFDictionary)
        for (red, green): (CGFloat, CGFloat) in [(1, 0), (0, 1)] {
            guard let context = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8,
                                          bytesPerRow: 0, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            context.setFillColor(red: red, green: green, blue: 0, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
            guard let image = context.makeImage() else { return nil }
            CGImageDestinationAddImage(gif, image, frame as CFDictionary)
        }
        return CGImageDestinationFinalize(gif) ? bytes as Data : nil
    }
    #endif

    /// A 24-bit BMP with a pattern of 4 by 4 cells in two colors. The cells show when a view cuts or stretches it.
    static func bitmap(width: Int, height: Int, palette: Int = 0) -> Data {
        let colors: [([UInt8], [UInt8])] = [
            ([0x99, 0x33, 0x00], [0x33, 0xAA, 0xFF]),
            ([0x22, 0x77, 0x44], [0x88, 0xEE, 0x99]),
            ([0x88, 0x22, 0x66], [0xDD, 0x88, 0xCC]),
            ([0x00, 0x44, 0x99], [0x44, 0xBB, 0xEE])
        ]
        let (darkColor, lightColor) = colors[palette]
        let rowBytes = (width * 3 + 3) / 4 * 4
        let pixelBytes = rowBytes * height
        var data = Data()
        func append16(_ value: Int) { withUnsafeBytes(of: UInt16(value).littleEndian) { data.append(contentsOf: $0) } }
        func append32(_ value: Int) { withUnsafeBytes(of: UInt32(value).littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: [0x42, 0x4D])
        append32(54 + pixelBytes); append32(0); append32(54)
        append32(40); append32(width); append32(height); append16(1); append16(24)
        append32(0); append32(pixelBytes); append32(2835); append32(2835); append32(0); append32(0)
        for y in 0..<height {
            for x in 0..<width {
                let dark = (x * 4 / width + y * 4 / height) % 2 == 0
                data.append(contentsOf: dark ? darkColor : lightColor)
            }
            data.append(contentsOf: [UInt8](repeating: 0, count: rowBytes - width * 3))
        }
        return data
    }
}
