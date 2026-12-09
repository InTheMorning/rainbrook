import Foundation
import MusicIndexFFI

/// ADR 0046 items 24 to 27: a Library match in Search.
public enum LibrarySearchRow: Equatable, Identifiable, Sendable {
    case release(LibraryRelease, matchedTrack: String?)
    case track(LibraryTrack)

    public var id: String {
        switch self {
        case .release(let release, _): "release:\(release.id)"
        case .track(let track): "track:\(track.id)"
        }
    }
}

/// The Rust function selects the matches. This function groups them in the Library sequence.
public func librarySearch(_ contents: LibraryContents, text: String, limit: Int = 5) -> [LibrarySearchRow] {
    guard limit > 0 else { return [] }
    var items: [SearchLibraryItem] = []
    for release in contents.releases {
        items.append(SearchLibraryItem(id: "release:\(release.id)", title: release.title,
                                       artist: release.artist, releaseTitle: ""))
        for track in release.tracks {
            items.append(SearchLibraryItem(id: "releaseTrack:\(release.id):\(track.id)", title: track.title,
                                           artist: track.artist, releaseTitle: release.title))
        }
    }
    for track in contents.singleTracks {
        items.append(SearchLibraryItem(id: "track:\(track.id)", title: track.title,
                                       artist: track.artist, releaseTitle: track.releaseTitle))
    }
    let matches = Set(libraryMatch(text: text, items: items))
    var rows: [LibrarySearchRow] = []
    for release in contents.releases {
        if matches.contains("release:\(release.id)") {
            rows.append(.release(release, matchedTrack: nil))
        } else if let track = release.tracks.first(where: {
            matches.contains("releaseTrack:\(release.id):\($0.id)")
        }) {
            rows.append(.release(release, matchedTrack: track.title))
        }
        if rows.count == limit { return rows }
    }
    for track in contents.singleTracks where matches.contains("track:\(track.id)") {
        rows.append(.track(track))
        if rows.count == limit { return rows }
    }
    return rows
}

public func librarySearchVisibleRows(
    _ rows: [LibrarySearchRow], before: [LibrarySearchRow], hasMessage: Bool
) -> [LibrarySearchRow] {
    guard hasMessage else { return rows }
    let ids = Set(before.map(\.id))
    return rows.filter { ids.contains($0.id) }
}

/// ADR 0044 items 5 to 14: the rows of the Library lists.
public enum LibraryLists {
    public struct FollowRow: ListSortable, Identifiable, Sendable {
        public var id: String { "\(follow.kind.rawValue):\(follow.key)" }
        public let follow: Follow
        public var curator: CuratorRow? = nil
        public var note: String? = nil
        public var artworkURL: URL? = nil
        /// False for a public playlist of the index that the listener does not follow (ADR 0044 item 36).
        public var isFollowed = true
        public var sortDate: Date? = nil
        public var title: String { curator?.title ?? follow.name }
        public var sortName: String { title }
        public var entityColor: ColorTokens.Pair {
            guard let curator = curator else {
                return follow.kind == .curator ? ColorTokens.curator
                    : follow.kind == .playlist ? ColorTokens.playlist : ColorTokens.artist
            }
            // musicindex ADR 0067 item 43: the first role gives the entity color of the dot. A nil role gives the
            // hollow dot in the feed color (musicindex ADR 0032 R-DOT-1).
            switch curator.label.role {
            case .artist: return ColorTokens.artist
            case .curator: return ColorTokens.curator
            case .label: return ColorTokens.label
            case .hosting: return ColorTokens.hosting
            case .producer: return ColorTokens.producer
            case .host: return ColorTokens.host
            case .author: return ColorTokens.author
            case .network: return ColorTokens.network
            case .sponsor: return ColorTokens.sponsor
            case nil: return ColorTokens.feed
            }
        }

        public func detail(timeZone: TimeZone = .current) -> String {
            guard let curator else { return note ?? "Following" }
            var parts = [curator.label.text]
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
        public var route: BrowserRoute {
            switch follow.kind {
            case .artistName: .artistName(key: follow.key, name: follow.name)
            case .artistPublisher: .artistPublisher(feedGuid: follow.key, name: follow.name)
            case .playlist: .playlist(feedGuid: follow.key, title: follow.name)
            case .curator: .curator(feedGuid: follow.key, name: follow.name)
            }
        }
    }

    /// ADR 0044 items 10 and 37: the sorted personal playlists.
    public static func personal(_ playlists: PersonalPlaylists, sort: ListSort) -> [PersonalPlaylist] {
        ListOrder.sorted(playlists.playlists, by: sort)
    }

    public static func releases(_ contents: LibraryContents, sort: ListSort) -> [LibraryRelease] {
        ListOrder.sorted(contents.releases, by: sort)
    }

    /// ADR 0046 item 13: filters releases without changing their sequence.
    public static func releases(
        _ releases: [LibraryRelease], show: ReleaseShow, state: (LibraryRelease) -> LibraryItemState
    ) -> [LibraryRelease] {
        releases.filter { release in
            switch show {
            case .all: return true
            case .privateOnly: return release.isPrivate
            case .downloadedOnly:
                switch state(release) {
                case .downloaded, .partly: return true
                default: return false
                }
            }
        }
    }

    /// ADR 0045 item 14: an added release must show with its message and Undo. When the filter hides the release,
    /// the filter changes to all releases.
    public static func show(_ show: ReleaseShow, keeping anchorID: String?, shownIDs: [String]) -> ReleaseShow {
        guard let anchorID, !shownIDs.contains(anchorID) else { return show }
        return .all
    }

    public static func tracks(_ contents: LibraryContents, sort: ListSort) -> [LibraryTrack] {
        ListOrder.sorted(contents.allTracks.filter { !$0.isPrivateShow }, by: sort)
    }

    public static func artists(
        _ contents: LibraryContents, follows: FollowList, sort: ListSort, data: LibraryArtists.Data? = nil
    ) -> [LibraryArtists.Row] {
        LibraryArtists.rows(contents, follows: follows, sort: sort, data: data)
    }

    public struct PublicData: Sendable {
        public let curators: [PlaylistPublisherRow]
        public let playlists: [RecentFeedRow]

        public init(curators: [PlaylistPublisherRow], playlists: [RecentFeedRow]) {
            self.curators = curators
            self.playlists = playlists
        }

        public static func read(client: MusicIndexClient, now: Double) async -> PublicData? {
            do {
                let capabilities = await client.readNodeOptions(now: now)
                guard capabilities.list.playlistLinks else { return nil }
                let curators: [PlaylistPublisherRow] = try await client.all(.playlistPublishers, now: now)
                let runner = ListRunner(list: RecentFeedsList(baseUrl: client.base.absoluteString), http: client.http)
                guard let playlists = await runner.all(
                    query: RecentFeedsQuery(artistKey: nil, medium: "musicL", limit: 200)
                ) else { return nil }
                return PublicData(curators: curators, playlists: playlists)
            } catch { return nil }
        }
    }

    public static func publicRows(_ follows: FollowList, sort: ListSort, data: PublicData? = nil) -> [FollowRow] {
        let curators = follows.follows.filter { $0.kind == .curator }
        let playlists = follows.follows.filter { $0.kind == .playlist }
        guard let data else {
            return [curators, playlists].flatMap {
                ListOrder.sorted($0.map { FollowRow(follow: $0) }, by: sort)
            }
        }
        let curatorKeys = Set(curators.map(\.key))
        let playlistKeys = Set(playlists.map(\.key))
        let route = data.curators.filter { curatorKeys.contains($0.feedGuid) }
        let loadedPlaylists = data.playlists.filter { playlistKeys.contains($0.feedGuid) }
        let details = curatorRows(
            route: route.map(\.curatorItem),
            links: loadedPlaylists.compactMap { $0.confirmedPublisher?.curatorLink },
            order: sort == .aToZ || sort == .zToA ? .title : .newest,
            reversed: sort == .oldest || sort == .zToA
        )
        let detailedKeys = Set(details.map(\.feedGuid))
        let detailedRows = details.compactMap { detail -> FollowRow? in
            guard let follow = curators.first(where: { $0.key == detail.feedGuid }) else { return nil }
            let image = route.first { $0.feedGuid == detail.feedGuid }?.imageURL.flatMap(URL.init(string:))
            return FollowRow(follow: follow, curator: detail, artworkURL: image)
        }
        let plainRows = ListOrder.sorted(curators.filter { !detailedKeys.contains($0.key) }
            .map { FollowRow(follow: $0) }, by: sort)
        let otherRows = playlists.compactMap { follow -> FollowRow? in
            let playlist = loadedPlaylists.first { $0.feedGuid == follow.key }
            if let publisher = playlist?.confirmedPublisher, curatorKeys.contains(publisher.feedGuid) { return nil }
            return FollowRow(follow: follow, note: playlist?.unconfirmedPublisher == nil ? nil : "unverified link")
        }
        return detailedRows + plainRows + ListOrder.sorted(otherRows, by: sort)
            + publicPlaylistRows(data.playlists, followed: playlistKeys, curators: curatorKeys, sort: sort)
    }

    /// ADR 0044 item 36: the public playlists of the index that the listener does not follow. They come after the
    /// follows. A playlist that a followed curator confirms is on the row of that curator.
    static func publicPlaylistRows(
        _ playlists: [RecentFeedRow], followed: Set<String>, curators: Set<String>, sort: ListSort
    ) -> [FollowRow] {
        let rows = playlists.compactMap { playlist -> FollowRow? in
            guard !followed.contains(playlist.feedGuid) else { return nil }
            if let publisher = playlist.confirmedPublisher, curators.contains(publisher.feedGuid) { return nil }
            return FollowRow(
                follow: Follow(kind: .playlist, key: playlist.feedGuid, name: playlist.title),
                note: playlist.subtitle ?? "", artworkURL: playlist.imageUrl.flatMap(URL.init(string:)),
                isFollowed: false, sortDate: playlist.releaseDate.map { Date(timeIntervalSince1970: Double($0)) }
            )
        }
        var seen = Set<String>()
        return ListOrder.sorted(rows.filter { seen.insert($0.id).inserted }, by: sort)
    }
}

extension PersonalPlaylist: ListSortable {
    public var sortName: String { name }
    public var sortDate: Date? { created }
}

extension PublisherLink {
    public var curatorLink: CuratorPlaylistLink {
        CuratorPlaylistLink(feedGuid: feedGuid, role: role, roleAgreement: roleAgreement)
    }
}
