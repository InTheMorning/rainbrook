import Foundation

/// ADR 0044 items 50 to 53: one row for each release and each track in the app.
public enum ItemRow {
    /// ADR 0044 item 50: the height of a release row and a track row, in points. Larger text makes a row taller.
    public static let height = 56.0
    /// The distance from the left edge of a row to its text, in points: the artwork of 44 points and the space after it.
    public static let textInset = 52.0
}

/// ADR 0044 item 51: the track numbers of one list have one column width. Thus the artwork and the title of each row
/// start at the same position, also from row 10. The number is at the right side of the column.
public enum NumberColumn {
    /// The text that gives the column its width: one "0" for each digit of the largest number. With no number, the
    /// list has no column.
    public static func widestText(_ numbers: some Sequence<Int>) -> String? {
        guard let largest = numbers.max() else { return nil }
        return String(repeating: "0", count: String(max(largest, 0)).count)
    }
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
