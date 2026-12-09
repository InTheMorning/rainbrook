import Foundation
import XCTest
@testable import RainbrookCore

final class ColorTokensTests: XCTestCase {
    private let message = "musicindex ADR 0032 R-DOT-2: change Rainbrook/Core/ColorTokens.swift to match tokens.json of musicindex-assets."

    private func tokens() throws -> [String: Any] {
        let url = try XCTUnwrap(
            Bundle.module.url(forResource: "tokens", withExtension: "json", subdirectory: "Vectors/musicindex-assets")
        )
        let data = try Data(contentsOf: url)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    private func group(_ object: [String: Any], _ path: String...) throws -> [String: Any] {
        var current = object
        for key in path {
            current = try XCTUnwrap(current[key] as? [String: Any], "tokens.json has no \(path.joined(separator: "."))")
        }
        return current
    }

    func testGrainMatchesTokenCopy() throws {
        let grain = try group(tokens(), "grain")
        XCTAssertEqual(GrainTile.svg, grain["svg"] as? String, message)
        let opacity = try group(grain, "opacity")
        XCTAssertEqual(ColorTokens.grainTile, grain["tile-px"] as? Int, message)
        XCTAssertEqual(ColorTokens.grainBlend, grain["blend"] as? String, message)
        XCTAssertEqual(ColorTokens.grainOpacity.dark, opacity["dark"] as? Double, message)
        XCTAssertEqual(ColorTokens.grainOpacity.light, opacity["light"] as? Double, message)
        for dark in [false, true] {
            XCTAssertEqual(ColorTokens.grainOpacity(dark: dark, reduceTransparency: true), 0)
            XCTAssertEqual(ColorTokens.grainOpacity(dark: dark, reduceTransparency: false),
                           dark ? ColorTokens.grainOpacity.dark : ColorTokens.grainOpacity.light)
        }
    }

    func testGlowMatchesTokenCopy() throws {
        let glow = try group(tokens(), "glow")
        let muted = try group(glow, "muted")
        let veil = try group(glow, "veil")
        for (key, value) in [("blur-px", ColorTokens.glowBlur), ("saturate", ColorTokens.glowSaturate),
                             ("max-opacity", ColorTokens.glowMaxOpacity), ("opacity-step", ColorTokens.glowOpacityStep),
                             ("min-contrast", ColorTokens.glowMinContrast), ("tint-opacity", ColorTokens.glowTintOpacity),
                             ("min-colorfulness", ColorTokens.glowMinColorfulness)] {
            XCTAssertEqual(value, glow[key] as? Double, message)
        }
        for (key, value) in [("sample-px", ColorTokens.glowSamplePixels), ("block-px", ColorTokens.glowBlockPixels),
                             ("candidates", ColorTokens.glowCandidates), ("image-count", ColorTokens.glowImageCount),
                             ("sample-timeout-ms", ColorTokens.glowSampleTimeoutMilliseconds)] {
            XCTAssertEqual(value, glow[key] as? Int, message)
        }
        XCTAssertEqual(ColorTokens.glowMutedEntityPercent, muted["entity-percent"] as? Double, message)
        XCTAssertEqual(ColorTokens.glowMutedArtOpacity, muted["art-opacity"] as? Double, message)
        XCTAssertEqual(ColorTokens.glowMutedArtBlend, muted["art-blend"] as? String, message)
        XCTAssertEqual(ColorTokens.glowVeilMidStop, veil["mid-stop"] as? Double, message)
        for (object, pair) in [(try group(glow, "safe-opacity"), ColorTokens.glowSafeOpacity),
                               (try group(veil, "top"), ColorTokens.glowVeilTop),
                               (try group(veil, "mid"), ColorTokens.glowVeilMid)] {
            XCTAssertEqual(pair.dark, object["dark"] as? Double, message)
            XCTAssertEqual(pair.light, object["light"] as? Double, message)
        }
    }

    func testTextMatchesTokenCopy() throws {
        let tokens = try tokens()
        for (theme, pair) in [("dark", ColorTokens.text), ("light", ColorTokens.text)] {
            XCTAssertEqual(theme == "dark" ? pair.dark : pair.light, try group(tokens, "color", theme)["text"] as? String, message)
        }
        for (theme, pair) in [("dark", ColorTokens.textMuted), ("light", ColorTokens.textMuted)] {
            XCTAssertEqual(theme == "dark" ? pair.dark : pair.light,
                           try group(tokens, "color", theme)["text-muted"] as? String, message)
        }
    }

    func testAccentMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.accent.dark, try group(tokens, "color", "dark")["accent"] as? String, message)
        XCTAssertEqual(ColorTokens.accent.light, try group(tokens, "color", "light")["accent"] as? String, message)
    }

    func testOnAccentMatchesAdr0063() throws {
        let rule = "musicindex ADR 0063 R-CHECK-5: the on-accent color is dark #0b0d13 and light #ffffff. "
            + "Change ColorTokens.onAccent in Rainbrook/Core/ColorTokens.swift."
        let tokens = try tokens()
        for theme in ["dark", "light"] {
            let value = theme == "dark" ? ColorTokens.onAccent.dark : ColorTokens.onAccent.light
            if let copy = try group(tokens, "color", theme)["on-accent"] as? String {
                XCTAssertEqual(value, copy, message)
            } else {
                XCTAssertEqual(value, theme == "dark" ? "#0b0d13" : "#ffffff", rule)
            }
        }
    }

    func testOnAccentLabelHasTextContrastOnAccent() throws {
        func luminance(_ hex: String) throws -> Double {
            let parts = try XCTUnwrap(ColorTokens.components(hex))
            func channel(_ value: Double) -> Double {
                value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channel(parts.red) + 0.7152 * channel(parts.green) + 0.0722 * channel(parts.blue)
        }
        for (label, fill) in [(ColorTokens.onAccent.dark, ColorTokens.accent.dark),
                              (ColorTokens.onAccent.light, ColorTokens.accent.light)] {
            let values = [try luminance(label), try luminance(fill)].sorted()
            let ratio = (values[1] + 0.05) / (values[0] + 0.05)
            XCTAssertGreaterThanOrEqual(ratio, 4.5,
                "musicindex ADR 0042 R-ACT-4: the Filled label \(label) on the accent \(fill) has \(ratio):1. "
                + "Use the on-accent token of musicindex ADR 0063 R-CHECK-5.")
        }
    }

    func testAccentTintMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.accentTint.dark, try group(tokens, "color", "dark")["accent-tint"] as? String, message)
        XCTAssertEqual(ColorTokens.accentTint.light, try group(tokens, "color", "light")["accent-tint"] as? String, message)
    }

    func testWarningMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.warning.dark, try group(tokens, "status", "dark")["warning"] as? String, message)
        XCTAssertEqual(ColorTokens.warning.light, try group(tokens, "status", "light-icon-and-text")["warning"] as? String, message)
    }

    func testDangerMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.danger.dark, try group(tokens, "status", "dark")["danger"] as? String, message)
        XCTAssertEqual(ColorTokens.danger.light, try group(tokens, "status", "light-icon-and-text")["danger"] as? String, message)
    }

    // Operator finding 8 of 2026-12-07: the split bars used the track entity color.
    func testShareMatchesTokenCopy() throws {
        let tokens = try tokens()
        for (scheme, keyPath) in [("dark", \ColorTokens.Pair.dark), ("light", \ColorTokens.Pair.light)] {
            let colors = try group(tokens, "color", scheme)
            XCTAssertEqual(ColorTokens.share[keyPath: keyPath], colors["share"] as? String, message)
            XCTAssertEqual(ColorTokens.shareTrack[keyPath: keyPath], colors["share-track"] as? String, message)
        }
    }

    func testBoostSheetBarsUseNoEntityColor() throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Rainbrook/BoostSheetSections.swift")
        let text = try String(contentsOf: source, encoding: .utf8)
        XCTAssertFalse(
            text.contains("ColorTokens.track"),
            "musicindex ADR 0082 R-ROUTES-7: a split bar uses ColorTokens.share and ColorTokens.shareTrack, "
                + "not the track entity color. Change Rainbrook/BoostSheetSections.swift."
        )
    }

    func testEachTokenValueParses() {
        for pair in [ColorTokens.accent, ColorTokens.accentTint, ColorTokens.danger,
                     ColorTokens.share, ColorTokens.shareTrack,
                     ColorTokens.selectedTop, ColorTokens.selectedBottom, ColorTokens.selectedEdge,
                     ColorTokens.selectedHighlight, ColorTokens.fillSoft] {
            XCTAssertNotNil(ColorTokens.components(pair.dark), pair.dark)
            XCTAssertNotNil(ColorTokens.components(pair.light), pair.light)
        }
    }

    func testSelectedColorsAndTrayFillMatchTokenCopy() throws {
        let tokens = try tokens()
        for (name, pair) in [
            ("selected-top", ColorTokens.selectedTop), ("selected-bottom", ColorTokens.selectedBottom),
            ("selected-edge", ColorTokens.selectedEdge), ("selected-highlight", ColorTokens.selectedHighlight),
            ("fill-soft", ColorTokens.fillSoft)
        ] {
            XCTAssertEqual(pair.dark, try group(tokens, "color", "dark")[name] as? String, message)
            XCTAssertEqual(pair.light, try group(tokens, "color", "light")[name] as? String, message)
        }
    }

    func testSegmentedDimensionsMatchTokenCopy() throws {
        let values = try group(tokens(), "shape", "segmented")
        for (name, value) in [
            ("track-radius", ColorTokens.segmentedTrackRadius), ("track-space", ColorTokens.segmentedTrackSpace),
            ("segment-radius", ColorTokens.segmentedSegmentRadius), ("label-space", ColorTokens.segmentedLabelSpace),
            ("minimum-label-space", ColorTokens.segmentedMinimumLabelSpace)
        ] {
            XCTAssertEqual(value, try XCTUnwrap(values[name] as? Double), message)
        }
    }

    func testEntityColorsAndTypeDotMatchTokenCopy() throws {
        let tokens = try tokens()
        for (name, pair) in [
            ("feed", ColorTokens.feed), ("track", ColorTokens.track), ("playlist", ColorTokens.playlist),
            ("artist", ColorTokens.artist), ("curator", ColorTokens.curator),
            ("label", ColorTokens.label), ("hosting", ColorTokens.hosting), ("producer", ColorTokens.producer),
            ("host", ColorTokens.host), ("author", ColorTokens.author), ("network", ColorTokens.network),
            ("sponsor", ColorTokens.sponsor)
        ] {
            XCTAssertEqual(pair.dark, try group(tokens, "entity", "dark")[name] as? String, message)
            XCTAssertEqual(pair.light, try group(tokens, "entity", "light")[name] as? String, message)
            XCTAssertNotNil(ColorTokens.components(pair.dark))
            XCTAssertNotNil(ColorTokens.components(pair.light))
        }
        XCTAssertEqual(ColorTokens.typeDotSize, try group(tokens, "shape", "type-dot")["size-px"] as? Double, message)
    }

    func testComponentsParsesRGBAWithLeadingDot() throws {
        let parts = try XCTUnwrap(ColorTokens.components("rgba(45, 123, 255, .18)"))
        XCTAssertEqual(parts.red, 45.0 / 255.0, accuracy: 0.000_001)
        XCTAssertEqual(parts.green, 123.0 / 255.0, accuracy: 0.000_001)
        XCTAssertEqual(parts.blue, 1)
        XCTAssertEqual(parts.alpha, 0.18, accuracy: 0.000_001)
    }

    func testComponentsParsesHexWithFullAlpha() throws {
        let parts = try XCTUnwrap(ColorTokens.components("#2d7bff"))
        XCTAssertEqual(parts.alpha, 1)
    }

    func testComponentsRejectsOtherForms() {
        XCTAssertNil(ColorTokens.components("rgb(1, 2, 3)"))
        XCTAssertNil(ColorTokens.components("rgba(1, 2, 3)"))
        XCTAssertNil(ColorTokens.components("rgba(300, 2, 3, .5)"))
        XCTAssertNil(ColorTokens.components("rgba(1, 2, 3, 2)"))
        XCTAssertNil(ColorTokens.components("2d7bff"))
    }
}
