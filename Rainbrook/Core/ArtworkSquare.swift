import Foundation

/// The side of the square artwork of the player screen.
/// The player gives this one value to the width and to the height, so the artwork cannot become a rectangle.
/// On 2026-12-06 the clip followed a flexible frame and not the square, and the artwork showed as a rectangle.
public enum ArtworkSquare {
    /// The side when neither the width nor the height has a limit, in points.
    public static let idealSide = 360.0

    /// The side for a proposed width and height. A nil or infinite value gives no limit.
    /// Only the width and the height make the side smaller (musicindex ADR 0165 R-VIDEO-4 items 3 and 4).
    public static func side(width: Double?, height: Double?) -> Double {
        let limits = [width, height].compactMap { $0 }.filter(\.isFinite)
        return max(0, limits.min() ?? idealSide)
    }

    /// The size of a picture that shows fully in the square. `aspect` is the width divided by the height.
    public static func picture(aspect: Double, side: Double) -> (width: Double, height: Double) {
        guard aspect.isFinite, aspect > 0 else { return (side, side) }
        return aspect >= 1 ? (side, side / aspect) : (side * aspect, side)
    }
}
