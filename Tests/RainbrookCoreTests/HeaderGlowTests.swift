import Foundation
import XCTest
@testable import RainbrookCore

final class HeaderGlowTests: XCTestCase {
    private func color(_ hex: String) -> HeaderGlow.Color { ColorTokens.components(hex)! }

    private func image(_ pixel: (Int, Int) -> [UInt8]) -> [UInt8] {
        (0 ..< 24).flatMap { y in (0 ..< 24).flatMap { x in pixel(x, y) } }
    }

    func testGrayAndColorfulSamples() throws {
        let gray = try XCTUnwrap(HeaderGlow.sample(rgba: image { _, _ in [128, 128, 128, 255] }))
        XCTAssertEqual(gray.score, 0)
        XCTAssertEqual(gray.blocks, Array(repeating: color("#808080"), count: 16))
        let colorful = try XCTUnwrap(HeaderGlow.sample(rgba: image { x, _ in
            x < 12 ? [255, 0, 0, 255] : [0, 0, 255, 255]
        }))
        XCTAssertGreaterThanOrEqual(colorful.score, 18)
        XCTAssertEqual(colorful.blocks.count, 16)
        XCTAssertEqual(colorful.blocks[0], color("#ff0000"))
        XCTAssertEqual(colorful.blocks[2], color("#0000ff"))
        XCTAssertNil(HeaderGlow.sample(rgba: []))
        XCTAssertNil(HeaderGlow.sample(rgba: Array(repeating: 0, count: 2303)))
    }

    func testLayerSelectionAndMissingSamples() {
        let urls = (0 ..< 9).map { URL(string: "https://example.invalid/\($0)")! }
        let gray = HeaderGlow.Sample(score: 0, blocks: [color("#808080")])
        let red = HeaderGlow.Sample(score: 30, blocks: [color("#ff0000")])
        let blue = HeaderGlow.Sample(score: 40, blocks: [color("#0000ff")])
        let threshold = HeaderGlow.Sample(score: 18, blocks: [color("#00ff00")])
        XCTAssertEqual(HeaderGlow.layer(samples: [:], candidates: []), .tint)
        XCTAssertNil(HeaderGlow.layer(samples: [:], candidates: urls))
        XCTAssertNil(HeaderGlow.layer(samples: [urls[0]: gray], candidates: Array(urls.prefix(2))))
        XCTAssertEqual(HeaderGlow.layer(samples: [urls[0]: gray], candidates: [urls[0]]), .muted(blocks: gray.blocks))
        XCTAssertEqual(HeaderGlow.layer(samples: [urls[0]: red, urls[1]: blue, urls[2]: threshold], candidates: urls),
                       .art(urls: [urls[1], urls[0]], blocks: blue.blocks + red.blocks))
        XCTAssertEqual(HeaderGlow.layer(samples: [urls[0]: threshold], candidates: urls),
                       .art(urls: [urls[0]], blocks: threshold.blocks))
        XCTAssertNil(HeaderGlow.layer(samples: [urls[8]: blue], candidates: urls))
        XCTAssertEqual(HeaderGlow.layer(samples: [urls[0]: red, urls[1]: red], candidates: Array(urls.prefix(2))),
                       .art(urls: Array(urls.prefix(2)), blocks: red.blocks + red.blocks))
    }

    func testTintStaysWhileTheFirstImageLoads() {
        let url = URL(string: "https://example.invalid/first")!
        let tint = HeaderGlow.next(samples: [:], candidates: [])
        let next = HeaderGlow.next(samples: [:], candidates: [url])
        XCTAssertEqual(HeaderGlow.ready(current: tint, next: next, loaded: []), tint,
                       "musicindex ADR 0021 R-ART-5: The tint stays while the first image loads.")
    }

    func testFirstImageShowsWithoutASample() {
        let url = URL(string: "https://example.invalid/first")!
        let next = HeaderGlow.next(samples: [:], candidates: [url])
        let shown = HeaderGlow.ready(current: nil, next: next, loaded: [url])
        XCTAssertEqual(shown?.urls, [url], "musicindex ADR 0021 R-ART-5: The first image shows.")
        XCTAssertNil(shown?.layer, "musicindex ADR 0021 R-ART-5: The glow has no layer before a sample.")
    }

    func testArtWaitsForBothImages() {
        let first = URL(string: "https://example.invalid/first")!
        let second = URL(string: "https://example.invalid/second")!
        let tint = HeaderGlow.next(samples: [:], candidates: [])
        let red = HeaderGlow.Sample(score: 30, blocks: [color("#ff0000")])
        let blue = HeaderGlow.Sample(score: 40, blocks: [color("#0000ff")])
        let next = HeaderGlow.next(samples: [first: red, second: blue], candidates: [first, second])
        XCTAssertEqual(next.urls, [second, first], "musicindex ADR 0021 R-ART-5: The art keeps the layer sequence.")
        XCTAssertEqual(HeaderGlow.ready(current: tint, next: next, loaded: [second]), tint,
                       "musicindex ADR 0021 R-ART-5: The tint stays while one image loads.")
        XCTAssertEqual(HeaderGlow.ready(current: tint, next: next, loaded: [first, second]), next,
                       "musicindex ADR 0021 R-ART-5: The art shows after the two images load.")
    }

    func testFailedImageKeepsTheOldGlow() {
        let first = URL(string: "https://example.invalid/first")!
        let second = URL(string: "https://example.invalid/second")!
        let gray = HeaderGlow.Sample(score: 0, blocks: [color("#808080")])
        let old = HeaderGlow.next(samples: [:], candidates: [first])
        let next = HeaderGlow.next(samples: [second: gray], candidates: [second])
        XCTAssertEqual(next.urls, [second], "musicindex ADR 0021 R-ART-5: The muted layer needs its first image.")
        XCTAssertEqual(HeaderGlow.ready(current: old, next: next, loaded: [first]), old,
                       "musicindex ADR 0021 R-ART-5: The current glow stays after an image load fails.")
    }

    func testTintNeedsNoImages() {
        let url = URL(string: "https://example.invalid/first")!
        let old = HeaderGlow.next(samples: [:], candidates: [url])
        let next = HeaderGlow.next(samples: [:], candidates: [])
        let shown = HeaderGlow.ready(current: old, next: next, loaded: [])
        XCTAssertEqual(shown?.layer, .tint, "musicindex ADR 0021 R-ART-5: The tint shows with no candidates.")
        XCTAssertEqual(shown?.urls, [], "musicindex ADR 0021 R-ART-5: The tint needs no images.")
    }

    func testFirstGlowWaitsForAnImage() {
        let url = URL(string: "https://example.invalid/first")!
        let next = HeaderGlow.next(samples: [:], candidates: [url])
        XCTAssertNil(HeaderGlow.ready(current: nil, next: next, loaded: []),
                     "musicindex ADR 0021 R-ART-5: The first glow waits for an image.")
    }

    private func contrast(_ text: HeaderGlow.Color, _ background: [Double]) -> Double {
        func luminance(_ c: [Double]) -> Double {
            let linear = c.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return zip(linear, [0.2126, 0.7152, 0.0722]).reduce(0) { $0 + $1.0 * $1.1 }
        }
        let a = luminance([text.red, text.green, text.blue]), b = luminance(background)
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    private func passes(_ blocks: [HeaderGlow.Color], opacity: Double, cover: Double, dark: Bool) -> Bool {
        let texts = [color(dark ? "#f5f5f7" : "#1d1d1f"), color(dark ? "#a1a1a6" : "#5c5c62")]
        return blocks.allSatisfy { block in
            let rgb = [block.red, block.green, block.blue]
            let gray = zip(rgb, [0.213, 0.715, 0.072]).reduce(0) { $0 + $1.0 * $1.1 }
            let saturated = rgb.map { min(1, max(0, gray + 1.7 * ($0 - gray))) }
            let weight = (dark ? 0.75 : 0.45) * opacity * cover
            let background = saturated.map { (dark ? 0 : 1) * (1 - weight) + $0 * weight }
            return texts.allSatisfy { contrast($0, background) >= 4.5 }
        }
    }

    func testArtOpacityIsMaximalForBothTextColors() {
        let blocks = ["#ffffff", "#000000", "#ff0000", "#00ff00", "#0000ff", "#808080"].map(color)
        for dark in [false, true] {
            for block in blocks {
                let layer = HeaderGlow.Layer.art(urls: [], blocks: [block])
                let opacity = HeaderGlow.opacity(layer: layer, entity: ColorTokens.artist, dark: dark)
                XCTAssertTrue((0 ... 0.85).contains(opacity))
                XCTAssertEqual(opacity * 100, (opacity * 100).rounded(), accuracy: 1e-10)
                XCTAssertTrue(passes([block], opacity: opacity, cover: 1, dark: dark))
                if opacity < 0.85 {
                    XCTAssertFalse(passes([block], opacity: opacity + 0.01, cover: 1, dark: dark))
                }
            }
        }
    }

    func testTintAndMutedOpacity() {
        let white = color("#ffffff")
        let entity = ColorTokens.Pair(dark: "#ffffff", light: "#ffffff")
        for dark in [false, true] {
            for (layer, cover) in [(HeaderGlow.Layer.tint, 0.45), (.muted(blocks: [white]), 0.61)] {
                let opacity = HeaderGlow.opacity(layer: layer, entity: entity, dark: dark)
                XCTAssertTrue(passes([white], opacity: opacity, cover: cover, dark: dark))
                if opacity < 0.85 {
                    XCTAssertFalse(passes([white], opacity: opacity + 0.01, cover: cover, dark: dark))
                }
            }
        }
        XCTAssertEqual(HeaderGlow.safeOpacity(dark: true), 0.24)
        XCTAssertEqual(HeaderGlow.safeOpacity(dark: false), 0.37)
    }

    func testMutedArtistGlowUsesLuminosityAndCoverage() {
        // These values use mutedGlowLayer and heroGlowOpacity from search.html, lines 3769–3825.
        for (value, expected) in [(0.0, 0.85), (0.5, 0.77), (1.0, 0.54)] {
            let block = HeaderGlow.Color(red: value, green: value, blue: value, alpha: 1)
            XCTAssertEqual(HeaderGlow.opacity(layer: .muted(blocks: [block]),
                                              entity: ColorTokens.artist, dark: true), expected)
        }
    }

    func testThemeExtremeValuesFromHeroGlowOpacity() {
        // The text colors are `text` and `text-muted` of tokens.json. The values come from a copy of
        // heroGlowOpacity of search.html (lines 3803 to 3825) with these colors.
        // White art in the light theme stays white. The muted text #5c5c62 keeps 6.64:1, so the result is the
        // maximum of 0.85. Black art in the dark theme stays black. The muted text #a1a1a6 keeps 8.16:1, so the
        // result is 0.85.
        XCTAssertEqual(HeaderGlow.opacity(layer: .art(urls: [], blocks: [color("#ffffff")]),
                                          entity: ColorTokens.artist, dark: false), 0.85)
        XCTAssertEqual(HeaderGlow.opacity(layer: .art(urls: [], blocks: [color("#000000")]),
                                          entity: ColorTokens.artist, dark: true), 0.85)
        // Black art in the light theme makes the background dark below the muted text: 0.37. White art in the
        // dark theme makes the background light below the muted text: 0.29.
        XCTAssertEqual(HeaderGlow.opacity(layer: .art(urls: [], blocks: [color("#000000")]),
                                          entity: ColorTokens.artist, dark: false), 0.37)
        XCTAssertEqual(HeaderGlow.opacity(layer: .art(urls: [], blocks: [color("#ffffff")]),
                                          entity: ColorTokens.artist, dark: true), 0.29)
    }
}
