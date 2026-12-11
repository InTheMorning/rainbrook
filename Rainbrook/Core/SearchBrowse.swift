import Foundation
import MusicIndexFFI

public enum BrowseTab: CaseIterable, Sendable {
    case releases, artists, tracks

    public var title: String {
        switch self {
        case .releases: "Releases"
        case .artists: "Artists"
        case .tracks: "Tracks"
        }
    }
}

public struct SearchBrowse: Sendable {
    public var tab: BrowseTab = .releases
    /// The node gives the list of the newest tracks (ADR 0050 item 17).
    public var recentTracks = false {
        didSet { if !tabs.contains(tab) { tab = .releases } }
    }
    public var tabs: [BrowseTab] { recentTracks ? [.releases, .artists, .tracks] : [.releases, .artists] }

    public init() {}

    public static func sortMenu(tab: BrowseTab, sorts: [ArtistBrowseSort]) -> [ArtistBrowseSort] {
        tab == .artists && sorts.count > 1 ? sorts : []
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

/// The selected letter of the rail. The crate owns the letters and their positions.
public struct LetterRail: Sendable {
    public static func spoken(_ letter: String) -> String {
        letter == "#" ? "Number or symbol" : letter
    }

    public private(set) var chosen: String?
    public var visible: String?
    public var value: String { chosen ?? visible ?? "#" }
    private var arrival: String?
    private var hasArrived = false

    public init() {}

    public mutating func choose(_ letter: String) {
        chosen = letter
        arrival = nil
        hasArrived = false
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
