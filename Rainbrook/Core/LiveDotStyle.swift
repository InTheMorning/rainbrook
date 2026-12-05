import Foundation

/// Values from musicindex ADR 0032 R-DOT-2.
public enum LiveDotStyle {
    /// The `shape.type-dot.size-px` value, in points.
    public static let sizePoints: Double = 8

    /// The `entity.dark.live` value.
    public static let darkHex = "#ff453a"

    /// The `entity.light.live` value.
    public static let lightHex = "#d70015"

    /// Returns the RGB parts of a `#rrggbb` value, from 0 to 1, or nil for another form.
    public static func rgb(_ hex: String) -> (red: Double, green: Double, blue: Double)? {
        let bytes = Array(hex.utf8)
        guard bytes.count == 7, bytes[0] == 35 else { return nil }

        func component(_ start: Int) -> Double? {
            let digits = String(decoding: bytes[start ..< start + 2], as: UTF8.self)
            guard let value = UInt8(digits, radix: 16) else { return nil }
            return Double(value) / 255
        }

        guard let red = component(1), let green = component(3), let blue = component(5) else {
            return nil
        }

        return (red, green, blue)
    }
}
