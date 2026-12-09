import Foundation
import MusicIndexFFI

/// ADR 0048 item 35: the sequence and the limit of the Tracks section.
public struct TrackSection: Equatable, Sendable {
    public let count: Int
    public let reversible: Bool

    public init(count: Int, reversible: Bool) {
        self.count = max(0, count)
        self.reversible = reversible
    }

    public var hasReverse: Bool { reversible && count >= 8 }
    public var showAllTitle: String? { count > 25 ? "Show all \(count)" : nil }

    /// musicindex ADR 0110 R-ROWS-2: the reversed sequence precedes the limit.
    public func indexes(showsAll: Bool, reversed: Bool) -> [Int] {
        let indexes = Array(0..<count)
        let ordered = reversed && hasReverse ? Array(indexes.reversed()) : indexes
        return showsAll ? ordered : Array(ordered.prefix(25))
    }

    /// musicindex ADR 0054 R-LIST-14 item 3: the name states the current sequence.
    public static func reverseName(kind: FeedPageKind, reversed: Bool) -> String {
        let order = kind == .publicPlaylist ? "Playlist Order" : "Track Order"
        return "Reverse, now \(order)" + (reversed ? ", Reversed" : "")
    }

    public static func footer(hasGrayTrack: Bool) -> String? {
        hasGrayTrack ? "A gray track cannot play." : nil
    }
}
