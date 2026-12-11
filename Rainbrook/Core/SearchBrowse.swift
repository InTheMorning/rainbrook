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

    public static func showsRail(tab: BrowseTab, sort: ArtistBrowseSort) -> Bool {
        tab == .artists && sort == .aToZ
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

public struct ArtistBrowseSection: Identifiable, Sendable {
    public let id: String
    public let heading: String?
    public var rows: [ArtistBrowseRow]

    public init(heading: String?, rows: [ArtistBrowseRow]) {
        self.id = heading ?? ""
        self.heading = heading
        self.rows = rows
    }
}

extension ArtistBrowseView {
    public var sections: [ArtistBrowseSection] {
        var sections: [ArtistBrowseSection] = []
        for row in rows {
            if let last = sections.indices.last, sections[last].heading == row.heading {
                sections[last].rows.append(row)
            } else {
                sections.append(ArtistBrowseSection(heading: row.heading, rows: [row]))
            }
        }
        return sections
    }
}

extension ArtistBrowseRow {
    public var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
}

extension RecentTrackRow: Identifiable {
    public var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
}

public struct LetterRail: Sendable {
    public static let letters = ["#"] + (65...90).map { String(UnicodeScalar($0)!) }

    public static func shown(limit: Int) -> [String] {
        let count = min(letters.count, max(2, limit))
        return (0..<count).map { index in
            letters[Int((Double(index) * Double(letters.count - 1) / Double(count - 1)).rounded())]
        }
    }

    /// The letter that the rail marks. A letter that the rail does not show gives the shown letter before it.
    public static func marked(_ letter: String?, in shown: [String]) -> String? {
        guard let letter, let index = letters.firstIndex(of: letter) else { return nil }
        return shown.last { (letters.firstIndex(of: $0) ?? letters.count) <= index }
    }

    public static func letter(at fraction: Double) -> String {
        guard fraction > 0 else { return letters[0] }
        guard fraction < 1 else { return letters[letters.count - 1] }
        return letters[Int(fraction * Double(letters.count))]
    }

    public static func spoken(_ letter: String) -> String {
        letter == "#" ? "Number or symbol" : letter
    }

    public static func step(from letter: String, by offset: Int) -> String {
        let index = letters.firstIndex(of: letter) ?? 0
        let boundedOffset = min(letters.count - 1, max(-(letters.count - 1), offset))
        return letters[min(letters.count - 1, max(0, index + boundedOffset))]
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
