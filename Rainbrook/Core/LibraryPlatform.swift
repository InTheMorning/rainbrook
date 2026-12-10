import Foundation
@_exported import MusicIndexFFI

extension LibraryTrack: Identifiable {
    public var id: String { trackGuid }
    public var audioURL: URL { URL(string: audioUrl)! }
    public var cover: Cover? { Cover(artworkURL, source: isPrivate ? .privateFeed : .index) }
    public var artworkURL: URL? { artworkUrl.flatMap(URL.init(string:)) }
    public var date: Date? { releaseDate.map { Date(timeIntervalSince1970: Double($0)) } }
    public var queueItem: QueueItem {
        QueueItem(feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
                  imageURL: artworkURL, audioURL: audioURL, durationSeconds: durationSeconds.map(Double.init))
    }
}
extension LibraryRelease: Identifiable {
    public var id: String { feedGuid }
    public var cover: Cover? { Cover(artworkURL, source: isPrivate ? .privateFeed : .index) }
    public var artworkURL: URL? { artworkUrl.flatMap(URL.init(string:)) }
    public var date: Date? { releaseDate.map { Date(timeIntervalSince1970: Double($0)) } }
}
extension LibraryArtistRow: Identifiable {
    public var sortName: String { title }
    public var date: Date? { sortDate.map { Date(timeIntervalSince1970: Double($0)) } }
    public var cover: Cover? { Cover(artworkURL, source: .index) }
    public var artworkURL: URL? { artworkUrl.flatMap(URL.init(string:)) }
    public var canSelect: Bool { !feedGuids.isEmpty }
    public var hollowDot: Bool { kind == .inferred }
    public var detail: String {
        feedGuids.isEmpty ? "Following" : ActionMessageText.count(feedGuids.count, unit: .release)
    }
    public var browserRoute: BrowserRoute? {
        switch route {
        case .name(let key, let name): .artistName(key: key, name: name)
        case .publisher(let guid, let name): .artistPublisher(feedGuid: guid, name: name)
        case nil: nil
        }
    }
}
extension LibraryFollowRow: Identifiable {
    public var artworkURL: URL? { artworkUrl.flatMap(URL.init(string:)) }
    public var browserRoute: BrowserRoute {
        switch route.kind {
        case .artistName: .artistName(key: route.key, name: route.name)
        case .artistPublisher: .artistPublisher(feedGuid: route.key, name: route.name)
        case .playlist: .playlist(feedGuid: route.key, title: route.name)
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
        default: return ColorTokens.feed
        }
    }
    public func detail(timeZone: TimeZone = .current) -> String {
        guard let curator else { return note ?? "Following" }
        var parts = [curator.label]
        if let count = curator.countText { parts.append(count) }
        if let seconds = curator.newestPlaylistAt {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.timeZone = timeZone
            formatter.dateFormat = "d MMM yyyy"
            parts.append(formatter.string(from: Date(timeIntervalSince1970: Double(seconds))))
        }
        return parts.joined(separator: " · ")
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
        feedGuid: String, trackGuid: String, title: String, artist: String,
        releaseTitle: String, typeWord: String, releaseDate: Date? = nil,
        durationSeconds: Int? = nil, artworkURL: URL? = nil, audioURL: URL,
        releaseKind: String? = nil, trackCount: Int? = nil,
        source: LibrarySource? = nil, medium: String? = nil, podcastGuid: String? = nil,
        valueBlocks: [StoredPrivateFeedValueBlock]? = nil
    ) {
        self.init(feedGuid: feedGuid, trackGuid: trackGuid, title: title, artist: artist,
                  artistInputs: nil, releaseTitle: releaseTitle, typeWord: typeWord,
                  releaseKind: releaseKind, trackCount: trackCount.map(Int64.init),
                  source: LibraryJSON.text(source), medium: medium, podcastGuid: podcastGuid,
                  valueBlocks: LibraryJSON.text(valueBlocks),
                  releaseDate: releaseDate.map { Int64($0.timeIntervalSince1970) },
                  artworkUrl: artworkURL?.absoluteString,
                  durationSeconds: durationSeconds.map(Int64.init), audioUrl: audioURL.absoluteString,
                  match: nil, itemGuid: nil, channelValueBlocks: nil)
    }
    public var librarySource: LibrarySource? {
        get { LibraryJSON.read(source) }
        set { source = LibraryJSON.text(newValue) }
    }
    public var storedValueBlocks: [StoredPrivateFeedValueBlock]? {
        get { LibraryJSON.read(valueBlocks) }
        set { valueBlocks = LibraryJSON.text(newValue) }
    }
}

extension LibraryRelease {
    public init(
        feedGuid: String, title: String, artist: String,
        typeWord: String, releaseDate: Date? = nil,
        artworkURL: URL? = nil, tracks: [LibraryTrack],
        releaseKind: String? = nil, trackCount: Int? = nil,
        source: LibrarySource? = nil, medium: String? = nil, podcastGuid: String? = nil,
        valueBlocks: [StoredPrivateFeedValueBlock]? = nil
    ) {
        self.init(feedGuid: feedGuid, title: title, artist: artist,
                  artistInputs: nil, typeWord: typeWord,
                  releaseKind: releaseKind, trackCount: trackCount.map(Int64.init),
                  source: LibraryJSON.text(source), medium: medium, podcastGuid: podcastGuid,
                  valueBlocks: LibraryJSON.text(valueBlocks),
                  releaseDate: releaseDate.map { Int64($0.timeIntervalSince1970) },
                  artworkUrl: artworkURL?.absoluteString,
                  tracks: tracks)
    }
    public var librarySource: LibrarySource? {
        get { LibraryJSON.read(source) }
        set { source = LibraryJSON.text(newValue) }
    }
    public var storedValueBlocks: [StoredPrivateFeedValueBlock]? {
        get { LibraryJSON.read(valueBlocks) }
        set { valueBlocks = LibraryJSON.text(newValue) }
    }
}

extension LibraryTrack {
    public var storedChannelValueBlocks: [StoredPrivateFeedValueBlock]? {
        get { LibraryJSON.read(channelValueBlocks) }
        set { channelValueBlocks = LibraryJSON.text(newValue) }
    }
    public init?(item: FeedPageItem, release: FeedPageRelease) {
        let page = FeedPageView(kind: .release, state: .idle, header: nil, release: release,
                                rows: [], canPlay: true)
        guard let track = try? libraryAddTracks(items: [item], pages: [page]).first else { return nil }
        self = track
    }
}
extension LibraryRelease {
    /// Gives no release when the page is not complete. The crate examines the state and the rows of the page.
    public init?(feedGuid: String, page: FeedPageView) {
        guard let items = try? libraryAddItems(target: .releaseFeed(feedGuid: feedGuid), page: page),
              case .release(let value) = items else { return nil }
        self = value
    }

    /// The release for the actions of a release page. A release in the Library keeps its actions while its page
    /// is not complete.
    public static func forActions(feedGuid: String, page: FeedPageView?, library: [LibraryRelease]) -> LibraryRelease? {
        page.flatMap { LibraryRelease(feedGuid: feedGuid, page: $0) } ?? library.first { $0.feedGuid == feedGuid }
    }
}
/// An action of **More**.
public enum MoreAction: CaseIterable, Sendable {
    case playNext, addToQueue, addToPlaylist, addToLibrary, download, removeDownload, removeFromLibrary
    case deletePlaylist, removeFromPlaylist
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

    /// A playlist row that ended without a track does not make the list incomplete.
    private static func hasAllTracks(page: FeedPageView?, release: LibraryRelease?) -> Bool {
        if let release { return !release.tracks.isEmpty }
        guard let page, page.kind == .publicPlaylist, page.state == .idle else { return false }
        return !page.items.isEmpty && !page.rows.contains(where: \.pending)
    }
}

enum LibraryJSON {
    static func text<T: Encodable>(_ value: T?) -> String? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return value.flatMap { try? encoder.encode($0) }.flatMap { String(data: $0, encoding: .utf8) }
    }
    static func read<T: Decodable>(_ text: String?) -> T? {
        text.flatMap { try? JSONDecoder().decode(T.self, from: Data($0.utf8)) }
    }
}

// Personal playlists keep the existing Swift JSON track format. The crate reads and writes that format.
extension LibraryTrack: Codable {
    public init(from decoder: any Decoder) throws {
        let value = try LibraryJSONValue(from: decoder)
        let data = try JSONEncoder().encode(["releases": LibraryJSONValue.array([]), "singleTracks": LibraryJSONValue.array([value])])
        let model = MusicIndexFFI.LibraryModel()
        _ = try model.update(event: .load(library: data, follows: nil))
        guard let track = model.view().singleTracks.first else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Cannot read the stored track."))
        }
        self = track
    }
    public func encode(to encoder: any Encoder) throws {
        let model = MusicIndexFFI.LibraryModel()
        let effects = try model.update(event: .addTrack(track: self))
        for case .saveLibrary(let data) in effects {
            let object = try JSONDecoder().decode([String: LibraryJSONValue].self, from: data)
            if case .array(let tracks) = object["singleTracks"], let track = tracks.first {
                try track.encode(to: encoder)
                return
            }
        }
        throw EncodingError.invalidValue(self, .init(codingPath: encoder.codingPath, debugDescription: "Cannot write the stored track."))
    }
}

private enum LibraryJSONValue: Codable {
    case object([String: LibraryJSONValue]), array([LibraryJSONValue]), string(String), integer(Int64), number(Double), bool(Bool), null
    init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer()
        if value.decodeNil() { self = .null }
        else if let x = try? value.decode(Bool.self) { self = .bool(x) }
        else if let x = try? value.decode(Int64.self) { self = .integer(x) }
        else if let x = try? value.decode(Double.self) { self = .number(x) }
        else if let x = try? value.decode(String.self) { self = .string(x) }
        else if let x = try? value.decode([LibraryJSONValue].self) { self = .array(x) }
        else { self = .object(try value.decode([String: LibraryJSONValue].self)) }
    }
    func encode(to encoder: any Encoder) throws {
        var value = encoder.singleValueContainer()
        switch self {
        case .object(let x): try value.encode(x)
        case .array(let x): try value.encode(x)
        case .string(let x): try value.encode(x)
        case .integer(let x): try value.encode(x)
        case .number(let x): try value.encode(x)
        case .bool(let x): try value.encode(x)
        case .null: try value.encodeNil()
        }
    }
}

extension LibraryArtistRow: ListSortable {
    public var sortDateForDisplay: Date? { date }
}
extension LibraryFollowRow: ListSortable {
    public var sortDateForDisplay: Date? { sortDate.map { Date(timeIntervalSince1970: Double($0)) } }
}
