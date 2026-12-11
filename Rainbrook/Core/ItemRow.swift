import Foundation

/// ADR 0044 items 50 to 53: one row for each release and each track in the app.
public enum ItemRow {
    /// ADR 0044 item 50: the height of a release row and a track row, in points. Larger text makes a row taller.
    public static let height = 56.0
    /// The distance from the left edge of a row to its text, in points: the artwork of 44 points and the space after it.
    public static let textInset = 52.0
}
