import Foundation

/// The highlight and status colors of musicindex-assets `tokens.json`. Operator choice, 2026-12-05: Rainbrook
/// uses the accent and the status colors of musicindex.org.
/// `ColorTokensTests` compares these values with the checked copy of that file
/// (musicindex ADR 0032 R-DOT-2).
public enum ColorTokens {
    /// One token with its dark and its light value, as `tokens.json` writes them.
    public struct Pair: Equatable, Sendable {
        public let dark: String
        public let light: String
    }

    /// `color.dark.accent` and `color.light.accent`: the tint of the app.
    public static let accent = Pair(dark: "#2d7bff", light: "#0a5bd6")

    /// `color.dark.accent-tint` and `color.light.accent-tint`: the fill of a selected chip.
    public static let accentTint = Pair(dark: "rgba(45, 123, 255, .18)", light: "rgba(10, 91, 214, .12)")

    /// `status.dark.danger` and `status.light-icon-and-text.danger`: the text of an error.
    public static let danger = Pair(dark: "#ff6961", light: "#c41e3a")

    /// The parts of a color from 0 to 1.
    public struct Components: Equatable, Sendable {
        public let red: Double
        public let green: Double
        public let blue: Double
        public let alpha: Double
    }

    /// Returns the parts of a `#rrggbb` or an `rgba(r, g, b, a)` value, or nil for another form.
    public static func components(_ value: String) -> Components? {
        if value.hasPrefix("#") {
            guard let rgb = LiveDotStyle.rgb(value) else { return nil }
            return Components(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        }
        guard value.hasPrefix("rgba("), value.hasSuffix(")") else { return nil }
        let inner = value.dropFirst(5).dropLast()
        let parts = inner.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 4,
              let red = UInt8(parts[0]), let green = UInt8(parts[1]), let blue = UInt8(parts[2]),
              let alpha = Double(parts[3].hasPrefix(".") ? "0" + parts[3] : parts[3]),
              (0 ... 1).contains(alpha)
        else { return nil }
        return Components(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255, alpha: alpha)
    }
}
