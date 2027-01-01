import Foundation
@_exported import MusicIndexFFI

/// Reads the Library view only when the revision of the model or the language changed (musicindex ADR 0117 R-CORE-1).
/// A new model needs a new reader, because its revision can be equal to the last one.
public struct LibraryViewReader {
    private var last: (revision: UInt64, language: String)?

    public init() {}

    public mutating func read(model: MusicIndexFFI.LibraryModel, language: String) -> LibraryView? {
        // Read the revision first. If the runner changes the model during the read, the next call detects the change.
        let revision = model.viewRevision()
        guard revision != last?.revision || language != last?.language else { return nil }
        let view = model.view(language: language)
        last = (revision, language)
        return view
    }
}

extension LibraryTrack: Identifiable {
    public var id: String { trackGuid }
    public var audioURL: URL { URL(string: audioUrl)! }
    public var cover: Cover? { Cover(artworkUrl, source: isPrivate ? .privateFeed : .index) }
    public var date: Date? { releaseDate.map { Date(timeIntervalSince1970: Double($0)) } }
    fileprivate var rowItem: RowItem {
        let isEpisode = isEpisode
        return RowItem(kind: isEpisode ? .episode : .track, credit: artist.isEmpty ? nil : artist,
                       feedTitle: releaseTitle, date: isEpisode ? pubDate : nil, durationSecs: durationSeconds)
    }

    public func rowLines(in list: RowList, language: String = appLanguage) -> [RowLine] {
        MusicIndexFFI.rowLines(list: list, item: rowItem, language: language)
    }

    public func rowLayout(in list: RowList) -> TrackRowLayout? {
        if list == .playlistPage { return .manyReleases }
        guard isEpisode else { return nil }
        switch list {
        case .libraryEpisodes, .showPage, .searchLibrary: return .episode
        default: return nil
        }
    }

    public var listeningLook: RowListeningLook { rowListeningLook(item: rowItem) }

    public var queueItem: QueueItem {
        QueueItem(group: group, feedGuid: feedGuid, trackGuid: trackGuid, title: title,
                  artist: artist.isEmpty ? nil : artist, imageAddress: artworkUrl, audioURL: audioURL, candidates: candidates,
                  versions: versions, durationSeconds: durationSeconds.map(Double.init), isExplicit: isExplicit)
    }
}
extension LibraryRelease: Identifiable {
    public var id: String { feedGuid }
    public var cover: Cover? { Cover(artworkUrl, source: isPrivate ? .privateFeed : .index) }
    public var date: Date? { releaseDate.map { Date(timeIntervalSince1970: Double($0)) } }

    public func rowLines(in list: RowList, matchedTrack: String? = nil, language: String = appLanguage) -> [RowLine] {
        let artist = artistInputs?.releaseArtistSource == "placeholder" || artist.isEmpty ? nil : artist
        let item = RowItem(kind: isShow ? .show : .release,
                           typeWord: storedTypeWordText(typeWord: typeWord, language: language),
                           credit: artist, itemTitle: matchedTrack)
        return MusicIndexFFI.rowLines(list: list, item: item, language: language)
    }
}
extension LibraryShowRow {
    public var cover: Cover? { Cover(artworkUrl, source: isPrivateKey(key: feedGuid) ? .privateFeed : .index) }

    public func rowLines(language: String = appLanguage) -> [RowLine] {
        let item = RowItem(kind: .show, credit: artist.isEmpty ? nil : artist)
        return MusicIndexFFI.rowLines(list: .libraryShows, item: item, language: language)
    }
}

extension PersonalPlaylist {
    public func rowLines(language: String = appLanguage) -> [RowLine] {
        let item = RowItem(kind: .playlist, count: UInt64(entries.count))
        return MusicIndexFFI.rowLines(list: .personalPlaylists, item: item, language: language)
    }
}
extension LibraryArtistRow: Identifiable {
    public var sortName: String { title }
    public var date: Date? { sortDate.map { Date(timeIntervalSince1970: Double($0)) } }
    public var cover: Cover? { Cover(artworkUrl, source: .index) }
    public var canSelect: Bool { !feedGuids.isEmpty }
    public var browserRoute: BrowserRoute? { route?.browserRoute }
}
extension LibraryArtistRoute {
    public var browserRoute: BrowserRoute {
        switch self {
        case .name(let key, let name): .artistName(key: key, name: name)
        case .publisher(let guid, let name): .artistPublisher(feedGuid: guid, name: name)
        }
    }
}
extension PlayerReleaseRoute {
    public var browserRoute: BrowserRoute { .feed(feedGuid: feedGuid, title: title, group: group) }
}
extension LibraryFollowRow: Identifiable {
    public var browserRoute: BrowserRoute {
        switch route.kind {
        case .artistName: .artistName(key: route.key, name: route.name)
        case .artistPublisher: .artistPublisher(feedGuid: route.key, name: route.name)
        case .playlist: .playlist(feedGuid: route.key, title: route.name)
        case .release: .release(feedGuid: route.key, title: route.name)
        case .curator: .curator(feedGuid: route.key, name: route.name)
        }
    }
    public var entityColor: ColorTokens.Pair {
        guard let curator else {
            return follow.kind == .curator ? ColorTokens.curator
                : follow.kind == .playlist ? ColorTokens.playlist : ColorTokens.artist
        }
        switch curator.role {
        case "artist": return ColorTokens.artist
        case "curator": return ColorTokens.curator
        case "label": return ColorTokens.label
        case "hosting": return ColorTokens.hosting
        case "producer": return ColorTokens.producer
        case "host": return ColorTokens.host
        case "author": return ColorTokens.author
        case "network": return ColorTokens.network
        case "sponsor": return ColorTokens.sponsor
        case "neutral": return ColorTokens.textMuted
        default: return ColorTokens.feed
        }
    }
}
extension LibrarySearchRow: Identifiable {
    public var id: String {
        switch self {
        case .release(let id, _, _), .track(let id, _): id
        }
    }
}

extension LibraryTrack {
    public init(
        group: MediumGroup, feedGuid: String, trackGuid: String, title: String, artist: String,
        releaseTitle: String, typeWord: String, releaseDate: Date? = nil,
        durationSeconds: Int? = nil, artworkURL: URL? = nil, audioURL: URL,
        releaseKind: String? = nil, trackCount: Int? = nil,
        source: String? = nil, medium: String? = nil, podcastGuid: String? = nil,
        valueBlocks: String? = nil
    ) {
        self.init(isExplicit: false, group: group, feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
                  artistInputs: nil, releaseTitle: releaseTitle, typeWord: typeWord,
                  releaseKind: releaseKind, trackCount: trackCount.map(Int64.init),
                  source: source, medium: medium, podcastGuid: podcastGuid,
                  valueBlocks: valueBlocks,
                  releaseDate: releaseDate.map { Int64($0.timeIntervalSince1970) },
                  artworkUrl: artworkURL?.absoluteString,
                  durationSeconds: durationSeconds.map(Int64.init), audioUrl: audioURL.absoluteString,
                  candidates: TrackSources.candidates(audioURL: audioURL.absoluteString), versions: [],
                  match: nil, itemGuid: nil, channelValueBlocks: nil)
    }
    public var librarySource: LibrarySource? {
        LibraryJSON.read(source)
    }
}

extension LibraryRelease {
    public init(
        group: MediumGroup, feedGuid: String, title: String, artist: String,
        typeWord: String, releaseDate: Date? = nil,
        artworkURL: URL? = nil, tracks: [LibraryTrack],
        releaseKind: String? = nil, trackCount: Int? = nil,
        source: String? = nil, medium: String? = nil, podcastGuid: String? = nil,
        valueBlocks: String? = nil, removedEpisodes: [String] = []
    ) {
        self.init(isExplicit: false, group: group, feedGuid: feedGuid, title: title, artist: artist,
                  artistInputs: nil, typeWord: typeWord,
                  releaseKind: releaseKind, trackCount: trackCount.map(Int64.init),
                  source: source, medium: medium, podcastGuid: podcastGuid,
                  valueBlocks: valueBlocks,
                  releaseDate: releaseDate.map { Int64($0.timeIntervalSince1970) },
                  artworkUrl: artworkURL?.absoluteString,
                  tracks: tracks, removedEpisodes: removedEpisodes)
    }
    public var librarySource: LibrarySource? {
        LibraryJSON.read(source)
    }

    /// The page of a Library release. A release that is not private opens in its group (musicindex ADR 0149
    /// R-PODSEARCH-5).
    public var route: BrowserRoute {
        isPrivate
            ? BrowserRoute.privateRelease(feedGuid: feedGuid, title: title)
            : BrowserRoute.feed(feedGuid: feedGuid, title: title, group: group)
    }
}

extension LibraryTrack {
    /// The Library track of a selected item on a loaded release page. The crate uses the page row of the same track,
    /// and the item only when the page has no such row (Rainbrook ADR 0044). Give the page with its rows.
    public init?(item: FeedPageItem, page: FeedPageView) {
        guard let track = try? libraryAddTracks(items: [item], pages: [page]).first else { return nil }
        self = track
    }
}
extension LibraryRelease {
    /// Gives no release when the page is not complete. The crate examines the state and the rows of the page.
    public init?(feedGuid: String, page: FeedPageView) {
        guard let items = try? libraryAddItems(target: .releaseFeed(feedGuid: feedGuid, group: page.group), page: page),
              case .release(let value) = items else { return nil }
        self = value
    }

    /// The release for the actions of a release page. A release in the Library keeps its actions while its page
    /// is not complete.
    public static func forActions(feedGuid: String, page: FeedPageView?, library: [LibraryRelease]) -> LibraryRelease? {
        let saved = library.first { $0.feedGuid == feedGuid }
        guard var release = page.flatMap({ LibraryRelease(feedGuid: feedGuid, page: $0) }) else { return saved }
        if let saved { release.removedEpisodes = saved.removedEpisodes }
        return release
    }

    /// The artist line of the release page while the index gives no answer (ADR 0044 item 54). It has no link, because
    /// the crate gives the link only with the page of the index.
    public var storedSubtitle: PageSubtitle? {
        let inputs = artistInputs ?? LibraryArtistInputs(releaseArtist: artist.isEmpty ? nil : artist,
                                                         releaseArtistSource: nil, publishers: [])
        return releaseCreditLine(medium: group == .podcast ? "podcast" : medium, releaseArtist: inputs.releaseArtist,
                                 releaseArtistSource: inputs.releaseArtistSource, language: appLanguage)
            .map { PageSubtitle(text: $0.text, isFallback: $0.fallback, link: nil) }
    }
    public var storedMetadataLine: PageMetadataLine? {
        releaseMetadataLine(typeWord: typeWord.isEmpty ? nil : storedTypeWordText(typeWord: typeWord, language: appLanguage),
                            releaseDate: releaseDate)
    }
    public var storedFooter: PageFooter? {
        pageTotalText(durations: tracks.map(\.durationSeconds), group: group, language: appLanguage)
            .map { PageFooter(date: releaseDate, total: $0) }
    }

    /// The stored tracks as the rows of the release page while the index gives no answer (ADR 0044 item 54).
    public func storedRows(showExplicit: Bool, language: String = appLanguage) -> [FeedPageRow] {
        let list: RowList = isShow ? .showPage : .releasePage
        return tracks.enumerated().map { index, track in
            let facts = track.rowItem
            let artist = track.artist.isEmpty ? nil : track.artist
            let item = FeedPageItem(isExplicit: track.isExplicit, group: track.group, feedGuid: track.feedGuid,
                                    trackGuid: track.trackGuid, title: track.title, artist: artist,
                                    imageUrl: track.artworkUrl, audioUrl: track.audioUrl, candidates: track.candidates,
                                    versions: track.versions, durationSecs: track.durationSeconds, pubDate: track.pubDate)
            return FeedPageRow(playBlock: playBlock(isExplicit: track.isExplicit, showExplicit: showExplicit),
                               isExplicit: track.isExplicit, id: UInt64(index), feedGuid: track.feedGuid,
                               trackGuid: track.trackGuid, title: track.title, titleIsFallback: false, artist: artist,
                               artistIsFallback: false, durationSecs: track.durationSeconds, imageUrl: track.artworkUrl,
                               pending: false, item: item, queueIndex: nil,
                               lines: MusicIndexFFI.rowLines(list: list, item: facts, language: language),
                               listening: rowListeningLook(item: facts))
        }
    }
}
/// The actions of a page while the index gives no answer. `rows` are the rows that the page shows: the stored tracks of
/// a Library release, or no row (ADR 0044 item 54).
public func pageActionsWithNoAnswer(kind: PageKind, rows: [FeedPageRow], downloads: PageDownloads?,
                                    library: PageLibrary?, group: MediumGroup) -> PageActions {
    pageActions(kind: kind, group: group, canPlay: rows.queue() != nil, hasFunding: false, hasInformation: false,
                trackCount: UInt32(clamping: rows.count), completeTracks: true, downloads: downloads, library: library,
                privateFeed: false, language: appLanguage)
}
extension MusicIndexFFI.LibraryView {
    /// The medium group of a feed in the Library, from its release or from one of its single tracks. Nil when the
    /// Library has no record of the feed (musicindex ADR 0149 R-PODSEARCH-5).
    public func group(feedGuid: String) -> MediumGroup? {
        releases.first { $0.feedGuid == feedGuid }?.group ?? allTracks.first { $0.feedGuid == feedGuid }?.group
    }
}

/// An action of **More**.
public enum MoreAction: CaseIterable, Sendable {
    case playNext, addToQueue, addToPlaylist, addToLibrary, download, removeDownload, removeFromLibrary
    case deletePlaylist, removeFromPlaylist

    public init?(_ action: TrackRowAction) {
        switch action {
        case .playNext: self = .playNext
        case .addToQueue: self = .addToQueue
        case .addToPlaylist: self = .addToPlaylist
        case .addToLibrary: self = .addToLibrary
        case .download: self = .download
        case .removeDownload: self = .removeDownload
        case .removeFromLibrary: self = .removeFromLibrary
        case .removeFromPlaylist: self = .removeFromPlaylist
        case .copyRssUrl, .removeFromUpNext, .markHeard, .information, .report: return nil
        }
    }
}

extension FeedPageView {
    /// True when the page can offer the action for all its tracks. An action that saves tracks needs the full track
    /// list. `release` is the release of `LibraryRelease.forActions`.
    public static func headerAllows(_ action: MoreAction, page: FeedPageView?, release: LibraryRelease?) -> Bool {
        switch action {
        case .addToPlaylist, .addToLibrary, .download: hasAllTracks(page: page, release: release)
        case .playNext, .addToQueue, .removeDownload, .removeFromLibrary, .deletePlaylist, .removeFromPlaylist: true
        }
    }

    /// True when the page has hidden tracks and the action saves the complete release. The app then reads the release
    /// again (musicindex ADR 0164 R-EXPLICIT-3 item 10). Its blocked tracks do not download (item 7).
    public func savesHiddenTracks(_ action: MoreAction) -> Bool {
        (action == .addToLibrary || action == .download) && hiddenCount > 0 && canAddRelease
    }

    /// A playlist row that ended without a track does not make the list incomplete. A release page that hides explicit
    /// tracks gives no release, but its actions can use the tracks that show (musicindex ADR 0164 R-EXPLICIT-3 item 4).
    private static func hasAllTracks(page: FeedPageView?, release: LibraryRelease?) -> Bool {
        if let release { return !release.tracks.isEmpty }
        if let page, page.canAddRelease { return true }
        guard let page, page.kind == .publicPlaylist, page.state == .idle else { return false }
        return !page.items.isEmpty && !page.rows.contains(where: \.pending)
    }
}

enum LibraryJSON {
    static func read<T: Decodable>(_ text: String?) -> T? {
        text.flatMap { try? JSONDecoder().decode(T.self, from: Data($0.utf8)) }
    }
}

extension LibraryArtistRow: ListSortable {
    public var sortDateForDisplay: Date? { date }
}
extension LibraryFollowRow: ListSortable {
    public var sortDateForDisplay: Date? { sortDate.map { Date(timeIntervalSince1970: Double($0)) } }
}
