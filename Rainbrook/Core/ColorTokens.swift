import Foundation
import MusicIndexFFI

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

    /// `color.dark.on-accent` and `color.light.on-accent` (musicindex ADR 0063 R-CHECK-5): the label of a Filled
    /// button on the accent (musicindex ADR 0042 R-ACT-4).
    public static let onAccent = Pair(dark: "#0b0d13", light: "#ffffff")

    /// `color.dark.accent-on-tint` and `color.light.accent-on-tint` (musicindex ADR 0130 R-ACT-13, values of
    /// musicindex ADR 0131 R-ACT-14 item 3): the label and the icon of a tinted button on `accentTint`.
    public static let accentOnTint = Pair(dark: "#6ba2ff", light: "#0954c6")

    /// `color.dark.background` and `color.light.background`: the tint plate below a tinted button in a page header
    /// with a glow (musicindex ADR 0131 R-ACT-14 item 1).
    public static let background = Pair(dark: "#0b0b0d", light: "#ffffff")

    /// `color.dark.share` and `color.light.share`: the fill of a split bar and of a summary bar segment
    /// (musicindex ADR 0082 R-ROUTES-1 item 5, R-ROUTES-4 item 3 and R-ROUTES-7).
    public static let share = Pair(dark: "#2d7bff", light: "#1a56c0")

    /// `color.dark.share-track` and `color.light.share-track`: the track of a split bar and the second stripe
    /// color of a fee segment.
    public static let shareTrack = Pair(dark: "rgba(45, 123, 255, .2)", light: "rgba(26, 86, 192, .16)")

    /// `status.dark.danger` and `status.light-icon-and-text.danger`: the text of an error.
    public static let danger = Pair(dark: "#ff6961", light: "#c41e3a")

    /// `status.dark.warning` and `status.light-icon-and-text.warning`: the failed download icon.
    public static let warning = Pair(dark: "#ff9f0a", light: "#a05a00")

    /// ADR 0041 item 9: the selected segment colors.
    public static let selectedTop = Pair(dark: "rgba(45, 123, 255, .24)", light: "rgba(10, 91, 214, .2)")
    public static let selectedBottom = Pair(dark: "rgba(45, 123, 255, .12)", light: "rgba(10, 91, 214, .1)")
    public static let selectedEdge = Pair(dark: "rgba(45, 123, 255, .34)", light: "rgba(10, 91, 214, .4)")
    public static let selectedHighlight = Pair(dark: "rgba(255, 255, 255, .14)", light: "rgba(255, 255, 255, .7)")

    /// ADR 0058 item 31: the text of a page header on the glow.
    public static let text = Pair(dark: "#f5f5f7", light: "#1d1d1f")
    /// ADR 0041 item 6: the secondary text of each screen, and of a page header on the glow.
    public static let textMuted = Pair(dark: "#a1a1a6", light: "#5c5c62")
    /// ADR 0041 item 7: the segmented control tray fill and dimensions.
    public static let fillSoft = Pair(dark: "rgba(118, 118, 128, .14)", light: "rgba(120, 120, 128, .08)")
    public static let segmentedTrackRadius: Double = 10
    public static let segmentedTrackSpace: Double = 2
    public static let segmentedSegmentRadius: Double = 8
    public static let segmentedLabelSpace: Double = 12
    public static let segmentedMinimumLabelSpace: Double = 4
    /// ADR 0041 item 7: the smallest scale of a label in a fixed-width segment.
    public static let segmentedMinimumLabelScale: Double = 0.75
    /// musicindex ADR 0021 R-ART-4 item 5: `shape.art-radius` of `tokens.json`. Rainbrook reads the pixels as points.
    public static let artRadiusFraction = 0.06
    public static let artRadiusMinimum: Double = 4

    /// musicindex ADR 0021 R-ART-4 item 5: the corner radius of a cover with this edge, in points. It is 6 % of the
    /// edge, rounded to a full point, and not less than the minimum.
    public static func artRadius(edge: Double) -> Double {
        max(artRadiusMinimum, (edge * artRadiusFraction).rounded())
    }

    public struct OpacityPair: Equatable, Sendable {
        public let dark: Double
        public let light: Double
    }

    /// ADR 0041 items 10 and 11: the grain values and the opacity with Reduce Transparency.
    public static let grainTile = 240
    public static let grainBlend = "overlay"
    public static let grainOpacity = OpacityPair(dark: 0.22, light: 0.28)

    public static func grainOpacity(dark: Bool, reduceTransparency: Bool) -> Double {
        reduceTransparency ? 0 : (dark ? grainOpacity.dark : grainOpacity.light)
    }

    /// musicindex ADR 0021 R-ART-5 items 1 to 3: the page header glow values.
    public static let glowBlur = 90.0
    public static let glowSaturate = 1.7
    public static let glowMaxOpacity = 0.85
    public static let glowOpacityStep = 0.01
    public static let glowMinContrast = 4.5
    public static let glowSafeOpacity = OpacityPair(dark: 0.24, light: 0.37)
    public static let glowTintOpacity = 0.45
    public static let glowMutedEntityPercent = 40.0
    public static let glowMutedArtOpacity = 0.35
    public static let glowMutedArtBlend = "luminosity"
    public static let glowVeilTop = OpacityPair(dark: 25, light: 55)
    public static let glowVeilMid = OpacityPair(dark: 60, light: 80)
    public static let glowVeilMidStop = 55.0
    public static let glowSamplePixels = 24
    public static let glowBlockPixels = 6
    public static let glowCandidates = 8
    public static let glowImageCount = 2
    public static let glowMinColorfulness = 18.0
    public static let glowSampleTimeoutMilliseconds = 4000

    public static let feed = Pair(dark: "#c4965b", light: "#8a5e21")
    public static let track = Pair(dark: "#008b99", light: "#008e9c")
    public static let playlist = Pair(dark: "#8edfad", light: "#006238")
    public static let artist = Pair(dark: "#fab5e5", light: "#723763")
    public static let curator = Pair(dark: "#eab9f9", light: "#663c73")
    /// musicindex ADR 0132 item 39: the entity color of a person. No screen uses it yet.
    public static let person = Pair(dark: "#dfbeff", light: "#5f3e7a")
    public static let label = Pair(dark: "#875ccf", light: "#8d62d5")
    public static let hosting = Pair(dark: "#7065d8", light: "#756bdf")
    public static let producer = Pair(dark: "#9158c8", light: "#975ecf")
    public static let host = Pair(dark: "#ffb4d9", light: "#763559")
    public static let author = Pair(dark: "#f3b7f0", light: "#6d396b")
    public static let network = Pair(dark: "#9a54c0", light: "#a05bc7")
    public static let sponsor = Pair(dark: "#a251b7", light: "#a957be")
    public static let typeDotSize: Double = 8

    /// musicindex ADR 0032 R-DOT-1: the entity color of a row dot of the binding.
    public static func entity(_ dot: RowDotColor) -> Pair {
        switch dot {
        case .feed: feed
        case .playlist: playlist
        case .track: track
        case .artist: artist
        case .label: label
        case .hosting: hosting
        case .curator: curator
        case .producer: producer
        case .host: host
        case .author: author
        case .network: network
        case .sponsor: sponsor
        // musicindex ADR 0158 R-AGREED-2 item 3: a label with only other roles has the muted text color.
        case .neutral: textMuted
        }
    }

    /// The look of a tinted button in each state (musicindex ADR 0131 R-ACT-14). The app style
    /// `TintedButtonStyle` draws from it, and `ColorTokensTests` measures it.
    public struct TintedButtonLook: Equatable, Sendable {
        /// The alpha that a state tint adds to `accentTint` (R-ACT-14 item 2: .03 or less).
        public static let stateAlphaStep = 0.03

        /// The opaque area below the tint.
        public enum Plate: Equatable, Sendable, CaseIterable {
            /// `background`, in a page header with a glow (R-ACT-14 item 1).
            case header
            /// The surface of a row in a grouped List (R-ACT-14 item 4).
            case groupedRow
            /// The surface of a row in a plain List (R-ACT-14 item 4).
            case plainRow

            /// The color of the plate. A row plate has the values of the system color that the app draws:
            /// `secondarySystemGroupedBackground` or `systemBackground`.
            public var colors: Pair {
                switch self {
                case .header: ColorTokens.background
                case .groupedRow: Pair(dark: "#1c1c1e", light: "#ffffff")
                case .plainRow: Pair(dark: "#000000", light: "#ffffff")
                }
            }
        }

        /// A tinted button that is not in a page header with a glow and not in a row: no tint plate (R-ACT-14 item 6).
        public static let plain = TintedButtonLook(plate: nil)

        /// A tinted button in a page header with a glow (musicindex ADR 0021 R-ART-5): a tint plate of
        /// `background` below the tint (R-ACT-14 item 1).
        public static let glowHeader = TintedButtonLook(plate: .header)

        /// A tinted button in a List row. The system highlights the row during a press, so the plate is always there
        /// (R-ACT-14 items 4 and 5).
        public static func row(_ plate: Plate) -> TintedButtonLook { TintedButtonLook(plate: plate) }

        /// The plate below the tint, or nil for no plate.
        public let plate: Plate?

        /// The alpha of the tint fill: the `accentTint` alpha at rest, plus `stateAlphaStep` when pressed.
        public func tintAlpha(base: Double, pressed: Bool) -> Double {
            pressed ? base + Self.stateAlphaStep : base
        }

        /// The opacity of the label and the icon. A state does not change it. Only a disabled button shows at 0.4.
        public func labelOpacity(enabled: Bool, pressed: Bool) -> Double {
            enabled ? 1 : 0.4
        }
    }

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
