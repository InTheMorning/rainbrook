import Foundation
import MusicIndexFFI

/// ADR 0044 items 50 to 53: one row for each release and each track in the app.
public enum ItemRow {
    /// ADR 0044 item 50: the height of a release row and a track row, in points. Larger text makes a row taller.
    public static let height = 56.0
    /// The distance from the left edge of a row to its text, in points: the artwork of 44 points and the space after it.
    public static let textInset = 52.0
}

/// ADR 0044 item 51: the **Follow** control of a list row.
public enum FollowControl: Equatable, Sendable {
    /// The symbol only, in a circle of 44 points, at the right of the row. The title and the second line keep one line
    /// each.
    case symbol
    /// The symbol and the word, below the row content.
    case symbolAndWord

    /// Operator choice of 2026-12-12: at a default text size, a row shows the symbol only. At an accessibility text
    /// size, the row shows the symbol and the word below its content.
    public static func control(isAccessibilitySize: Bool) -> FollowControl {
        isAccessibilitySize ? .symbolAndWord : .symbol
    }

    /// The word of the control and its accessibility label. The symbol-only control keeps this label.
    public static func label(isFollowing: Bool) -> String { isFollowing ? appText("Following") : appText("Follow") }

    /// The SF Symbol of the control.
    public static func symbolName(isFollowing: Bool) -> String { isFollowing ? "person.fill" : "person.badge.plus" }
}

/// musicindex ADR 0141 R-TRACKROW-1: the number column of a list has the width of two digits. A list with a number of
/// three or more digits makes the column as wide as that number. The number is at the center of the column.
public enum NumberColumn {
    /// The text that gives the column its width: one "0" for each digit of the largest number, and two or more. With
    /// no number, the list has no column.
    public static func widestText(_ numbers: some Sequence<Int>) -> String? {
        guard let largest = numbers.max() else { return nil }
        return String(repeating: "0", count: max(2, String(max(largest, 0)).count))
    }
}

/// musicindex ADR 0141 R-TRACKROW-3: the track that plays now. Two feeds can have a track with the same GUID, so a row
/// compares the two GUIDs.
public struct PlayingTrack: Equatable, Sendable {
    public let feedGuid: String
    public let trackGuid: String

    public init(_ item: QueueItem) {
        feedGuid = item.feedGuid
        trackGuid = item.trackGuid
    }

    public func isRow(feedGuid: String?, trackGuid: String?) -> Bool {
        self.feedGuid == feedGuid && self.trackGuid == trackGuid
    }
}

/// musicindex ADR 0141 R-TRACKROW-4: the track row of a list.
public enum TrackRowLayout: Equatable, Sendable {
    /// R-TRACKROW-2: the tracks of one release. The row shows the number, and the duration is the second line.
    case oneRelease
    /// R-TRACKROW-3: tracks from many releases. The second line is "artist · duration", and the row has no number.
    case manyReleases
    case episode

    /// The minimum height of the row in points. A title on two lines makes a row of one release taller.
    public static func minHeight(_ layout: TrackRowLayout?) -> Double {
        layout == .oneRelease ? 64 : ItemRow.height
    }

    /// R-TRACKROW-2 and R-TRACKROW-3: the title of a track row shows on one or two lines.
    public static func titleLines(_ layout: TrackRowLayout?, isAccessibilitySize: Bool = false) -> Int? {
        isAccessibilitySize ? nil : (layout == nil ? 1 : 2)
    }

    public static func coverSize(_ layout: TrackRowLayout?) -> Double {
        switch layout {
        case .episode: 54
        case .manyReleases: 48
        default: 44
        }
    }

    public static func showsNumber(_ layout: TrackRowLayout?) -> Bool {
        layout != .episode && layout != .manyReleases
    }

    public static func feedPage(kind: FeedPageKind, group: MediumGroup) -> TrackRowLayout {
        guard kind == .release else { return .manyReleases }
        return group == .podcast ? .episode : .oneRelease
    }
}
