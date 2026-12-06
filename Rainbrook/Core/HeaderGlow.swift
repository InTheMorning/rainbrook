import Foundation

/// ADR 0040 item 31 and musicindex ADR 0021 R-ART-5: the glow of a page header.
public enum HeaderGlow {
    public typealias Color = ColorTokens.Components

    public struct Sample: Equatable, Sendable {
        public let score: Double
        public let blocks: [Color]

        public init(score: Double, blocks: [Color]) {
            self.score = score
            self.blocks = blocks
        }
    }

    public enum Layer: Equatable, Sendable {
        case art(urls: [URL], blocks: [Color])
        case muted(blocks: [Color])
        case tint
    }

    /// Values from musicindex/search.html, lines 1286–1345, 102–107, 179–184 and 3684–3866.
    public enum Style {
        public static let candidateLimit = 8
        public static let minimumColorfulness = 18.0
        public static let minimumContrast = 4.5
        public static let maximumOpacity = 0.85
        public static let saturation = 1.7
        public static let tint = 0.45
        public static let mutedTint = 0.4
        public static let mutedArt = 0.35
        public static let height = 560.0
        public static let insetTop = -200.0
        public static let insetHorizontal = -80.0
        public static let insetBottom = -40.0
        public static let blurRadius = 90.0
        public static let transitionSeconds = 0.3
        public static let veilMiddlePosition = 0.55
        public static let darkVeilTop = 0.25
        public static let lightVeilTop = 0.55
        public static let darkVeilMiddle = 0.6
        public static let lightVeilMiddle = 0.8
        public static let darkSafeOpacity = 0.24
        public static let lightSafeOpacity = 0.37
    }

    public static func sample(rgba: [UInt8]) -> Sample? {
        guard rgba.count == 24 * 24 * 4 else { return nil }
        var rgSum = 0.0, ybSum = 0.0, rgSquare = 0.0, ybSquare = 0.0
        for i in stride(from: 0, to: rgba.count, by: 4) {
            let r = Double(rgba[i]), g = Double(rgba[i + 1]), b = Double(rgba[i + 2])
            let rg = r - g, yb = (r + g) / 2 - b
            rgSum += rg
            ybSum += yb
            rgSquare += rg * rg
            ybSquare += yb * yb
        }
        let rgMean = rgSum / 576, ybMean = ybSum / 576
        let variance = rgSquare / 576 - rgMean * rgMean + ybSquare / 576 - ybMean * ybMean
        let score = sqrt(max(0, variance)) + 0.3 * sqrt(rgMean * rgMean + ybMean * ybMean)
        var blocks: [Color] = []
        for by in stride(from: 0, to: 24, by: 6) {
            for bx in stride(from: 0, to: 24, by: 6) {
                var r = 0.0, g = 0.0, b = 0.0
                for y in by ..< by + 6 {
                    for x in bx ..< bx + 6 {
                        let i = (y * 24 + x) * 4
                        r += Double(rgba[i])
                        g += Double(rgba[i + 1])
                        b += Double(rgba[i + 2])
                    }
                }
                blocks.append(color([r, g, b].map { $0 / (36 * 255) }))
            }
        }
        return Sample(score: score, blocks: blocks)
    }

    public static func layer(samples: [URL: Sample], candidates: [URL]) -> Layer? {
        let candidates = Array(candidates.prefix(Style.candidateLimit))
        guard !candidates.isEmpty else { return .tint }
        let measured = candidates.enumerated().compactMap { index, url -> (Int, URL, Sample)? in
            samples[url].map { (index, url, $0) }
        }
        guard !measured.isEmpty else { return nil }
        let colorful = measured.filter { $0.2.score >= Style.minimumColorfulness }.sorted {
            $0.2.score == $1.2.score ? $0.0 < $1.0 : $0.2.score > $1.2.score
        }
        guard !colorful.isEmpty else {
            return measured.count == candidates.count ? .muted(blocks: measured.flatMap { $0.2.blocks }) : nil
        }
        let picks = colorful.prefix(2)
        return .art(urls: picks.map { $0.1 }, blocks: picks.flatMap { $0.2.blocks })
    }

    public static func safeOpacity(dark: Bool) -> Double {
        dark ? Style.darkSafeOpacity : Style.lightSafeOpacity
    }

    public static func opacity(layer: Layer, entity: ColorTokens.Pair, dark: Bool) -> Double {
        guard let entity = ColorTokens.components(dark ? entity.dark : entity.light) else {
            return safeOpacity(dark: dark)
        }
        let colors: [(Color, Double)]
        switch layer {
        case .tint:
            colors = [(entity, Style.tint)]
        case .art(_, let blocks):
            colors = blocks.map { ($0, 1) }
        case .muted(let blocks):
            colors = blocks.map { mutedLayer(art: $0, entity: entity) }
        }
        let background = dark ? 0.0 : 1.0
        // The header text on the glow uses `text` and `text-muted` of tokens.json, as --text and --muted of
        // search.html. The muted gray of iOS gives less than 4.5:1 on white.
        let texts = [ColorTokens.text, ColorTokens.textMuted].compactMap {
            ColorTokens.components(dark ? $0.dark : $0.light)
        }
        let veil = dark ? Style.darkVeilTop : Style.lightVeilTop
        var result = 0
        for step in 1 ... Int((Style.maximumOpacity * 100).rounded()) {
            let passes = colors.allSatisfy { source, cover in
                let weight = (1 - veil) * Double(step) / 100 * cover
                let under = color(channels(saturate(source)).map { background + weight * ($0 - background) })
                return texts.allSatisfy { contrastRatio($0, under) >= Style.minimumContrast }
            }
            guard passes else { break }
            result = step
        }
        return Double(result) / 100
    }

    private static func channels(_ color: Color) -> [Double] { [color.red, color.green, color.blue] }

    private static func color(_ values: [Double]) -> Color {
        Color(red: values[0], green: values[1], blue: values[2], alpha: 1)
    }

    private static func luminance(_ color: Color) -> Double {
        let values = channels(color).map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * values[0] + 0.7152 * values[1] + 0.0722 * values[2]
    }

    private static func contrastRatio(_ a: Color, _ b: Color) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    private static func saturate(_ color: Color) -> Color {
        let r = color.red, g = color.green, b = color.blue, s = Style.saturation
        return self.color([
            (0.213 + 0.787 * s) * r + (0.715 - 0.715 * s) * g + (0.072 - 0.072 * s) * b,
            (0.213 - 0.213 * s) * r + (0.715 + 0.285 * s) * g + (0.072 - 0.072 * s) * b,
            (0.213 - 0.213 * s) * r + (0.715 - 0.715 * s) * g + (0.072 + 0.928 * s) * b
        ].map { min(1, max(0, $0)) })
    }

    private static func mutedLayer(art: Color, entity: Color) -> (Color, Double) {
        func lum(_ c: [Double]) -> Double { 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2] }
        let art = channels(art), entity = channels(entity)
        var blend = entity.map { $0 + lum(art) - lum(entity) }
        let l = lum(blend), low = blend.min()!, high = blend.max()!
        if low < 0 { blend = blend.map { l + ($0 - l) * l / (l - low) } }
        if high > 1 { blend = blend.map { l + ($0 - l) * (1 - l) / (high - l) } }
        let tint = Style.mutedTint, opacity = Style.mutedArt
        let cover = opacity + tint * (1 - opacity)
        let values = (0 ..< 3).map { i in
            (opacity * ((1 - tint) * art[i] + tint * blend[i]) + (1 - opacity) * tint * entity[i]) / cover
        }
        return (color(values), cover)
    }
}
