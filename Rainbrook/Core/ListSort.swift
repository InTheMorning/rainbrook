import Foundation
import MusicIndexFFI

extension ListSort: RawRepresentable, CaseIterable {
    public static var allCases: [Self] { [.newest, .oldest, .aToZ, .zToA] }
    public var rawValue: String {
        switch self {
        case .newest: "newest"
        case .oldest: "oldest"
        case .aToZ: "aToZ"
        case .zToA: "zToA"
        }
    }
    public init?(rawValue: String) {
        guard let value = Self.allCases.first(where: { $0.rawValue == rawValue }) else { return nil }
        self = value
    }
    public var title: String {
        switch self {
        case .newest: "Newest"
        case .oldest: "Oldest"
        case .aToZ: "A to Z"
        case .zToA: "Z to A"
        }
    }
}

public enum ListView: String, Codable, CaseIterable, Sendable {
    case rows, tiles
}

/// ADR 0044 item 10: the sorts and the default view of each list.
public enum ListID: String, CaseIterable, Sendable {
    case artists, releases, tracks, playlists

    public var sorts: [ListSort] {
        libraryListSorts(list: libraryList)
    }

    public var title: String { rawValue.capitalized }
    public var libraryList: MusicIndexFFI.LibraryList {
        switch self {
        case .artists: .artists
        case .releases: .releases
        case .tracks: .tracks
        case .playlists: .playlists
        }
    }
    public var defaultView: ListView {
        switch self {
        case .artists, .tracks, .playlists: .rows
        case .releases: .tiles
        }
    }
}

public protocol ListSortable {
    var sortName: String { get }
    var sortDateForDisplay: Date? { get }
}

extension LibraryTrack: ListSortable {
    public var sortName: String { title }
    public var sortDateForDisplay: Date? { date }
}

extension LibraryRelease: ListSortable {
    public var sortName: String { title }
    public var sortDateForDisplay: Date? { date }
}

public enum ListOrder {
    /// ADR 0044 items 11 and 12: sorts names naturally and puts missing dates last.
    public static func sorted<Row: ListSortable>(_ rows: [Row], by sort: ListSort) -> [Row] {
        rows.sorted { left, right in
            switch sort {
            case .aToZ:
                return left.sortName.localizedStandardCompare(right.sortName) == .orderedAscending
            case .zToA:
                return left.sortName.localizedStandardCompare(right.sortName) == .orderedDescending
            case .newest, .oldest:
                switch (left.sortDateForDisplay, right.sortDateForDisplay) {
                case let (left?, right?): return sort == .newest ? left > right : left < right
                case (_?, nil): return true
                case (nil, _): return false
                }
            }
        }
    }

    /// ADR 0044 item 12: gives the letter sections in the direction of the sort.
    public static func letterSections<Row: ListSortable>(
        _ rows: [Row], by sort: ListSort, presorted: Bool = false
    ) -> [(letter: String, rows: [Row])] {
        let ordered = presorted ? rows : sorted(rows, by: sort)
        guard sort == .aToZ || sort == .zToA else { return [(letter: "", rows: ordered)] }
        if presorted {
            var sections: [(letter: String, rows: [Row])] = []
            for row in ordered {
                let heading = letter(of: row.sortName)
                if sections.last?.letter == heading {
                    sections[sections.count - 1].rows.append(row)
                } else {
                    sections.append((letter: heading, rows: [row]))
                }
            }
            return sections
        }
        let groups = Dictionary(grouping: ordered) { letter(of: $0.sortName) }
        let letters = groups.keys.sorted(by: sort == .aToZ ? (<) : (>))
        return letters.map { (letter: $0, rows: groups[$0] ?? []) }
    }

    private static func letter(of name: String) -> String {
        guard let first = name.first else { return "#" }
        let folded = String(first).folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
            .uppercased()
        guard folded.utf8.count == 1, let scalar = folded.unicodeScalars.first,
              (65...90).contains(scalar.value) else { return "#" }
        return folded
    }
}
