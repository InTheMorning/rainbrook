import Foundation
import MusicIndexFFI

/// ADR 0048 item 35: the sequence and the limit of the Tracks section. The crate gives Reverse, the order and the
/// toggle (musicindex ADR 0054 R-LIST-13 item 7 and R-LIST-14). The app adds the limit of 25 rows.
public struct TrackSection: Equatable, Sendable {
    public let kind: PageKind
    public let count: Int

    public init(kind: PageKind, count: Int) {
        self.kind = kind
        self.count = max(0, count)
    }

    private var trackCount: UInt32 { UInt32(clamping: count) }
    public var showAllTitle: String? { count > 25 ? "Show all \(count)" : nil }

    /// musicindex ADR 0110 R-ROWS-2: the reversed sequence precedes the limit.
    public func indexes(showsAll: Bool, reversed: Bool) -> [Int] {
        let ordered = pageTrackOrder(kind: kind, trackCount: trackCount, reversed: reversed).map { Int($0) }
        return showsAll ? ordered : Array(ordered.prefix(25))
    }

    /// The Reverse toggle, or nil for a page with no Reverse (musicindex ADR 0054 R-LIST-14).
    public func reverseItem(reversed: Bool) -> PageReverseItem? {
        pageReverseItem(kind: kind, trackCount: trackCount, reversed: reversed)
    }

    public static func footer(hasGrayTrack: Bool) -> String? {
        hasGrayTrack ? "A gray track cannot play." : nil
    }
}
