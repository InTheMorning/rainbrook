import Foundation

/// ADR 0044 items 50 to 53: one row for each release and each track in the app.
public enum ItemRow {
    /// ADR 0044 item 50: the height of a release row and a track row, in points. Larger text makes a row taller.
    public static let height = 56.0
    /// The distance from the left edge of a row to its text, in points: the artwork of 44 points and the space after it.
    public static let textInset = 52.0

    /// musicindex ADR 0032 R-DOT-1 item 5: a dot has a type word, or the heading of the list gives the type. Only
    /// **Artists** of the Library has tiles with a dot and no type word (ADR 0044 item 13).
    public static func tileShowsTypeDot(typeWord: String, listGivesType: Bool) -> Bool {
        !typeWord.isEmpty || listGivesType
    }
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
    public static func symbolName(isFollowing: Bool) -> String { isFollowing ? "checkmark" : "plus" }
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

/// musicindex ADR 0141 R-TRACKROW-4: the track row of a list.
public enum TrackRowLayout: Equatable, Sendable {
    /// R-TRACKROW-2: the tracks of one release. The row shows the number, and the duration is the second line.
    case oneRelease
    /// R-TRACKROW-3: tracks from many releases. The second line is "artist · duration", and the row has no number.
    case manyReleases
}

/// musicindex ADR 0141 R-TRACKROW-2 and R-TRACKROW-3: the number and the second line of a track row.
public struct TrackRowLines: Equatable, Sendable {
    public static let separator = " · "
    public let number: Int?
    /// The artist part of the second line. A row of one release has no artist part.
    public let artist: String?
    /// The publish date of a podcast episode. Only a row of one show has it.
    public let date: String?
    public let duration: String?

    public init(layout: TrackRowLayout, number: Int?, artist: String?, date: String? = nil, durationSeconds: Int?) {
        self.number = layout == .oneRelease ? number : nil
        self.artist = layout == .manyReleases ? artist.flatMap { $0.isEmpty ? nil : $0 } : nil
        self.date = layout == .oneRelease ? date : nil
        duration = durationSeconds.map { playTimeText(seconds: Double($0)) }
    }

    /// The second line, for example "Artist · 3:05" or "Nov 27, 2026 · 1:42:10".
    public var secondLine: String { [artist, date, duration].compactMap { $0 }.joined(separator: Self.separator) }

    /// The minimum height of the row in points. A title on two lines makes a row of one release taller.
    public static func minHeight(_ layout: TrackRowLayout?) -> Double {
        layout == .oneRelease ? 64 : ItemRow.height
    }

    /// R-TRACKROW-2 and R-TRACKROW-3: the title of a track row shows on one or two lines.
    public static func titleLines(_ layout: TrackRowLayout?) -> Int { layout == nil ? 1 : 2 }

    /// R-TRACKROW-3 item 1.2: a long second line of a playlist row wraps, so the duration stays in view. The second
    /// line of a release row is the duration, with the publish date before it for an episode.
    public static func secondLineLimit(_ layout: TrackRowLayout?) -> Int? { layout == .manyReleases ? nil : 1 }
}

/// ADR 0044 item 51: the durations of one list have one column width, so each state icon is at the same position.
public enum DurationColumn {
    /// The text that gives the column its width: the longest duration of the list, with space for "12:40" or more.
    /// Thus a subsequent page with such a duration does not move the icons. With no duration, the list has no column.
    public static func widestText(_ seconds: some Sequence<Int?>) -> String? {
        guard let longest = seconds.compactMap({ $0 }).max() else { return nil }
        let text = playTimeText(seconds: Double(max(longest, 600)))
        return String(text.map { $0.isNumber ? "0" : $0 })
    }
}
