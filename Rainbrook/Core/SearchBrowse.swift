import Foundation
import MusicIndexFFI

extension BrowseTab {
    /// The crate gives the word of each tab (musicindex ADR 0158 R-AGREED-3 item 7).
    public var title: String { browseTabTitle(tab: self, language: appLanguage) }
}

public struct SearchBrowse: Sendable {
    public var tab: BrowseTab = .releases
    public var releaseFilter: ReleaseFilter = .all
    /// The node gives the list of the newest tracks (ADR 0050 item 17).
    public var recentTracks = false {
        didSet { if !tabs.contains(tab) { tab = .releases } }
    }
    /// The crate gives the tabs in their sequence (musicindex ADR 0158 R-AGREED-3 item 7). **Tracks** shows only when
    /// the node gives the list of the newest tracks (ADR 0050 item 17).
    public var tabs: [BrowseTab] {
        browseTabs().filter { $0 != .tracks || recentTracks }
    }

    public init() {}

    public static func sortMenu(tab: BrowseTab, sorts: [ArtistBrowseSort]) -> [ArtistBrowseSort] {
        (tab == .artists || tab == .backstage) && sorts.count > 1 ? sorts : []
    }

    /// ADR 0050 item 9, the operator choice of 2026-12-18: the Library list whose saved view a browse tab shows and
    /// changes, or nil when the tab has rows only. **Releases** and **Podcasts** have art on each row, and the Library
    /// keeps a show as a release, so both share the view of the Library **Releases**. **Artists** has names with no
    /// feed and no art, and **Tracks** has tracks (musicindex ADR 0053 R-LIST-10). Search results stay rows.
    public static func viewList(tab: BrowseTab, hasQuery: Bool) -> ListID? {
        !hasQuery && (tab == .releases || tab == .podcasts) ? .releases : nil
    }

    /// The query of the browse tab **Releases**. **Try Again** sends the same query, so the crate sends the failed
    /// request again and keeps the rows.
    public static func releasesQuery(for filter: ReleaseFilter) -> RecentFeedsQuery {
        RecentFeedsQuery(artistKey: nil, medium: nil, limit: nil, releases: filter)
    }
    /// ADR 0050 item 31: the newest shows of the group podcast.
    public static let podcastsQuery = RecentFeedsQuery(artistKey: nil, medium: nil, limit: nil, group: .podcast)
}

extension SearchListView {
    /// The view before the node options arrive. It has each scope of the crate, so the scope row is complete from the
    /// first search text. Rainbrook for Android starts with the same view.
    public static func first(baseUrl: String) -> SearchListView {
        SearchList(baseUrl: baseUrl, options: nodeOptions(status: 0, body: Data()).list).view(language: appLanguage)
    }
}

/// The runners of the browse tabs **Artists** and **Backstage**. Each tab has its own list of the crate (musicindex
/// ADR 0158 R-AGREED-3 items 1 and 4). The first selection of a tab opens its list, and a subsequent selection keeps it.
@MainActor
public final class ArtistBrowseRunners {
    private var runners: [BrowseTab: ListRunner<ArtistBrowseList>] = [:]

    public init() {}

    public func runner(for tab: BrowseTab) -> ListRunner<ArtistBrowseList>? { runners[tab] }

    /// Gives the runner of `tab`, or nil for a tab with no artist list.
    public func open(
        _ tab: BrowseTab, baseUrl: String, options: NodeOptions, http: any MusicIndexHTTP, filter: SavedCatalogFilter,
        scene: SceneActivity
    ) async -> ListRunner<ArtistBrowseList>? {
        if let runner = runners[tab] { return runner }
        let list: ArtistBrowseList
        switch tab {
        case .artists: list = ArtistBrowseList(baseUrl: baseUrl, artistNewest: options.artistNewest)
        case .backstage:
            // Stophammer ADR 0133: the crate sends the agreed role filter only to a node that lists it.
            list = ArtistBrowseList.backstage(baseUrl: baseUrl, artistNewest: options.artistNewest,
                                              browseAgreedRoleOtherThan: options.browseAgreedRoleOtherThan)
        default: return nil
        }
        let runner = ListRunner(list: list, http: http)
        runners[tab] = runner
        await runner.bindFilter(filter)
        await runner.sendState(of: scene)
        await runner.send(.open)
        return runner
    }
}

extension ArtistBrowseSort {
    public var title: String {
        switch self {
        case .aToZ: ListSort.aToZ.title
        case .newest: ListSort.newest.title
        }
    }
}

extension ArtistBrowseView {
    public func rows(of group: ArtistBrowseGroup) -> ArraySlice<ArtistBrowseRow> {
        rows.dropFirst(Int(group.firstRow)).prefix(Int(group.rows))
    }
}

extension RecentTrackRow: Identifiable {}

/// Tells the artist list when a row near its start asks for the earlier rows. While the list puts its rows at the correct
/// position, it can show other rows for a moment, so a row that appears then starts no load.
public struct EarlierRowsEdge: Sendable {
    private var edge: Set<String> = []
    private var shown: Set<String> = []
    private var isSettling = false

    public init() {}

    public mutating func setRows(_ ids: some Sequence<String>) {
        edge = Set(ids.prefix(20))
    }

    public mutating func startSettling() {
        isSettling = true
    }

    /// True when the appearance of the row starts a load.
    public mutating func appeared(_ id: String) -> Bool {
        shown.insert(id)
        return !isSettling && edge.contains(id)
    }

    public mutating func disappeared(_ id: String) {
        shown.remove(id)
    }

    /// The rows have their correct position. True when a row near the start still shows, so its load starts now.
    public mutating func settled() -> Bool {
        isSettling = false
        return !shown.isDisjoint(with: edge)
    }

    /// True when a row near the start shows and the rows have their correct position.
    public var showsEdge: Bool { !isSettling && !shown.isDisjoint(with: edge) }
}

/// The page loads that the rows of an artist list ask for. The screen keeps each browse list, so the rows of a list
/// that does not show can appear. Such a row starts no load. When the list shows again, its rows ask again.
public struct ArtistRowDemand: Sendable {
    public struct Loads: Equatable, Sendable {
        public var later = false
        public var earlier = false

        public init(later: Bool = false, earlier: Bool = false) {
            self.later = later
            self.earlier = earlier
        }
    }

    public var earlierRows = EarlierRowsEdge()
    private var later: Set<String> = []
    private var shown: Set<String> = []

    public init() {}

    public mutating func setRows(_ ids: [String], laterEdgeCount: Int = 20) {
        earlierRows.setRows(ids)
        later = Set(ids.suffix(laterEdgeCount))
    }

    /// The loads that the appearance of the row starts.
    public mutating func appeared(_ id: String, isShown: Bool) -> Loads {
        shown.insert(id)
        let earlier = earlierRows.appeared(id)
        return isShown ? Loads(later: later.contains(id), earlier: earlier) : Loads()
    }

    public mutating func disappeared(_ id: String) {
        shown.remove(id)
        earlierRows.disappeared(id)
    }

    /// The loads that start when the list shows again, from the rows that it has on the screen.
    public func shownAgain() -> Loads {
        Loads(later: !shown.isDisjoint(with: later), earlier: earlierRows.showsEdge)
    }
}

/// The selected letter of the rail. The crate owns the letters and their positions.
public struct LetterRail: Sendable {
    public static func spoken(_ letter: String) -> String {
        letter == "#" ? appText("Number or symbol") : letter
    }

    public private(set) var chosen: String?
    public var visible: String?
    public var value: String { chosen ?? visible ?? "#" }
    /// The letter that the rail marks. Until the list arrives at the chosen letter, the visible rows are those of the
    /// list before the jump.
    public var marked: String? { hasArrived ? visible : chosen ?? visible }
    private var arrival: String?
    private var hasArrived = false

    public init() {}

    public mutating func choose(_ letter: String) {
        chosen = letter
        arrival = nil
        hasArrived = false
    }

    /// The jump to the chosen letter was not sent, so the rail marks the visible rows again.
    public mutating func cancelChoice() {
        chosen = nil
    }

    public mutating func arrived(_ letter: String?) {
        arrival = letter
        hasArrived = true
        visible = letter
    }

    public mutating func show(_ letter: String?) {
        visible = letter
        if hasArrived, letter != arrival {
            chosen = nil
            arrival = nil
            hasArrived = false
        }
    }
}

public enum ReleaseListItem: Identifiable, Sendable {
    case release(RecentFeedRow)
    case singles(SinglesGroup)

    public var id: String {
        switch self {
        case .release(let row): "release:\(row.id)"
        case .singles(let group): "singles:\(group.id)"
        }
    }

    public static func items(in view: RecentFeedsView) -> [Self] {
        view.items.compactMap { item in
            switch item {
            case .release(let index):
                view.rows.indices.contains(Int(index)) ? .release(view.rows[Int(index)]) : nil
            case .singles(let group):
                .singles(group)
            }
        }
    }

    public var artwork: EntityCoverArtwork {
        switch self {
        case .release(let row):
            Cover(row.imageUrl, source: .index).map(EntityCoverArtwork.image) ?? .placeholder
        case .singles(let group):
            EntityArtworkInput.singles(coverURLs: group.coverImageUrls).resolve()
        }
    }
}

extension ReleaseSection {
    public func listedRows<Row>(in source: [Row]) -> [Row] {
        rows.compactMap { source.indices.contains(Int($0)) ? source[Int($0)] : nil }
    }
}
