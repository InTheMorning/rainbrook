import Foundation

/// The side of the square artwork of the player screen.
/// The player gives this one value to the width and to the height, so the artwork cannot become a rectangle.
/// On 2026-12-06 the clip followed a flexible frame and not the square, and the artwork showed as a rectangle.
public enum ArtworkSquare {
    /// The largest side, in points.
    public static let maximumSide = 360.0

    /// The side for a proposed width and height. A nil or infinite value gives no limit.
    /// The side is not more than the width, the height or maximumSide, and not less than 0.
    public static func side(width: Double?, height: Double?) -> Double {
        let limits = [width, height].compactMap { $0 }.filter(\.isFinite)
        return max(0, limits.reduce(maximumSide, min))
    }
}
