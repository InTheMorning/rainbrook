import Foundation

/// ADR 0058 item 31 and musicindex ADR 0021 R-ART-5: the glow of a page header.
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

    public struct Shown: Equatable, Sendable {
        public let layer: Layer?
        public let urls: [URL]
    }

    public enum Style {
        public static let height = 560.0
        public static let insetTop = -200.0
        public static let insetHorizontal = -80.0
        public static let insetBottom = -40.0
        public static let transitionSeconds = 0.3
    }

    public static func sample(rgba: [UInt8]) -> Sample? {
        let size = ColorTokens.glowSamplePixels, block = ColorTokens.glowBlockPixels
        let pixels = Double(size * size)
        guard rgba.count == size * size * 4 else { return nil }
        var rgSum = 0.0, ybSum = 0.0, rgSquare = 0.0, ybSquare = 0.0
        for i in stride(from: 0, to: rgba.count, by: 4) {
            let r = Double(rgba[i]), g = Double(rgba[i + 1]), b = Double(rgba[i + 2])
            let rg = r - g, yb = (r + g) / 2 - b
            rgSum += rg
            ybSum += yb
            rgSquare += rg * rg
            ybSquare += yb * yb
        }
        let rgMean = rgSum / pixels, ybMean = ybSum / pixels
        let variance = rgSquare / pixels - rgMean * rgMean + ybSquare / pixels - ybMean * ybMean
        let score = sqrt(max(0, variance)) + 0.3 * sqrt(rgMean * rgMean + ybMean * ybMean)
        var blocks: [Color] = []
        for by in stride(from: 0, to: size, by: block) {
            for bx in stride(from: 0, to: size, by: block) {
                var r = 0.0, g = 0.0, b = 0.0
                for y in by ..< by + block {
                    for x in bx ..< bx + block {
                        let i = (y * size + x) * 4
                        r += Double(rgba[i])
                        g += Double(rgba[i + 1])
                        b += Double(rgba[i + 2])
                    }
                }
                blocks.append(color([r, g, b].map { $0 / (Double(block * block) * 255) }))
            }
        }
        return Sample(score: score, blocks: blocks)
    }

    public static func layer(samples: [URL: Sample], candidates: [URL]) -> Layer? {
        let candidates = Array(candidates.prefix(ColorTokens.glowCandidates))
        guard !candidates.isEmpty else { return .tint }
        let measured = candidates.enumerated().compactMap { index, url -> (Int, URL, Sample)? in
            samples[url].map { (index, url, $0) }
        }
        guard !measured.isEmpty else { return nil }
        let colorful = measured.filter { $0.2.score >= ColorTokens.glowMinColorfulness }.sorted {
            $0.2.score == $1.2.score ? $0.0 < $1.0 : $0.2.score > $1.2.score
        }
        guard !colorful.isEmpty else {
            return measured.count == candidates.count ? .muted(blocks: measured.flatMap { $0.2.blocks }) : nil
        }
        let picks = colorful.prefix(ColorTokens.glowImageCount)
        return .art(urls: picks.map { $0.1 }, blocks: picks.flatMap { $0.2.blocks })
    }

    public static func next(samples: [URL: Sample], candidates: [URL]) -> Shown {
        let layer = layer(samples: samples, candidates: candidates)
        let urls: [URL] = switch layer {
        case .art(let urls, _): urls
        case .muted, nil: Array(candidates.prefix(1))
        case .tint: []
        }
        return Shown(layer: layer, urls: urls)
    }

    public static func ready(current: Shown?, next: Shown, loaded: Set<URL>) -> Shown? {
        next.urls.allSatisfy { loaded.contains($0) } ? next : current
    }

    public static func safeOpacity(dark: Bool) -> Double {
        dark ? ColorTokens.glowSafeOpacity.dark : ColorTokens.glowSafeOpacity.light
    }

    public static func opacity(layer: Layer, entity: ColorTokens.Pair, dark: Bool) -> Double {
        guard let entity = ColorTokens.components(dark ? entity.dark : entity.light) else {
            return safeOpacity(dark: dark)
        }
        let colors: [(Color, Double)]
        switch layer {
        case .tint:
            colors = [(entity, ColorTokens.glowTintOpacity)]
        case .art(_, let blocks):
            colors = blocks.map { ($0, 1) }
        case .muted(let blocks):
            colors = blocks.map { mutedLayer(art: $0, entity: entity) }
        }
        let background = dark ? 0.0 : 1.0
        let texts = [ColorTokens.text, ColorTokens.textMuted].compactMap {
            ColorTokens.components(dark ? $0.dark : $0.light)
        }
        let veil = dark ? ColorTokens.glowVeilTop.dark / 100 : ColorTokens.glowVeilTop.light / 100
        var result = 0
        for step in 1 ... Int((ColorTokens.glowMaxOpacity / ColorTokens.glowOpacityStep).rounded()) {
            let passes = colors.allSatisfy { source, cover in
                let weight = (1 - veil) * Double(step) * ColorTokens.glowOpacityStep * cover
                let under = color(channels(saturate(source)).map { background + weight * ($0 - background) })
                return texts.allSatisfy { contrastRatio($0, under) >= ColorTokens.glowMinContrast }
            }
            guard passes else { break }
            result = step
        }
        return Double(result) * ColorTokens.glowOpacityStep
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
        let r = color.red, g = color.green, b = color.blue, s = ColorTokens.glowSaturate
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
        let tint = ColorTokens.glowMutedEntityPercent / 100, opacity = ColorTokens.glowMutedArtOpacity
        let cover = opacity + tint * (1 - opacity)
        let values = (0 ..< 3).map { i in
            (opacity * ((1 - tint) * art[i] + tint * blend[i]) + (1 - opacity) * tint * entity[i]) / cover
        }
        return (color(values), cover)
    }
}
