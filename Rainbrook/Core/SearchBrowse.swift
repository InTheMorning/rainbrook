import Foundation
import MusicIndexFFI

public enum BrowseTab: CaseIterable, Sendable {
    case releases, artists, tracks, podcasts

    public var title: String {
        switch self {
        case .releases: "Releases"
        case .artists: "Artists"
        case .tracks: "Tracks"
        case .podcasts: "Podcasts"
        }
    }
}

public struct SearchBrowse: Sendable {
    public var tab: BrowseTab = .releases
    /// The node gives the list of the newest tracks (ADR 0050 item 17).
    public var recentTracks = false {
        didSet { if !tabs.contains(tab) { tab = .releases } }
    }
    /// ADR 0050 item 1: **Podcasts** is the last tab in each case (musicindex ADR 0149 R-PODSEARCH-4).
    public var tabs: [BrowseTab] {
        recentTracks ? [.releases, .artists, .tracks, .podcasts] : [.releases, .artists, .podcasts]
    }

    public init() {}

    public static func sortMenu(tab: BrowseTab, sorts: [ArtistBrowseSort]) -> [ArtistBrowseSort] {
        tab == .artists && sorts.count > 1 ? sorts : []
    }

    /// ADR 0050 item 9, the operator choice of 2026-12-18: the Library list whose saved view a browse tab shows and
    /// changes, or nil when the tab has rows only. **Releases** and **Podcasts** have art on each row, and the Library
    /// keeps a show as a release, so both share the view of the Library **Releases**. **Artists** has names with no
    /// feed and no art, and **Tracks** has tracks (musicindex ADR 0053 R-LIST-10). Search results stay rows.
    public static func viewList(tab: BrowseTab, hasQuery: Bool) -> ListID? {
        !hasQuery && (tab == .releases || tab == .podcasts) ? .releases : nil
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

extension ArtistBrowseRow {
    public var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
}

extension RecentTrackRow: Identifiable {
    public var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
}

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
}

/// The selected letter of the rail. The crate owns the letters and their positions.
public struct LetterRail: Sendable {
    public static func spoken(_ letter: String) -> String {
        letter == "#" ? "Number or symbol" : letter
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
