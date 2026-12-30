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

    /// ADR 0041 item 6: the iOS secondary label color has 4.0:1 on white (agent screenshots, 2026-12-30).
    func testNoViewUsesTheSystemSecondaryTextColor() throws {
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Rainbrook")
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            where file.pathExtension == "swift" {
            for line in try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines) {
                let code = line.trimmingCharacters(in: .whitespaces)
                // `case .secondary` is a text role of the app, not the system style.
                guard !code.hasPrefix("//"), !code.hasPrefix("case .secondary") else { continue }
                XCTAssertNil(code.range(of: #"\.secondary\b|\.secondaryLabel\b"#, options: .regularExpression),
                    "ADR 0041 item 6: secondary text uses .textMuted, not the iOS secondary color. "
                    + "Change Rainbrook/\(file.lastPathComponent): \(code)")
            }
        }
    }

    func testAccentMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.accent.dark, try group(tokens, "color", "dark")["accent"] as? String, message)
        XCTAssertEqual(ColorTokens.accent.light, try group(tokens, "color", "light")["accent"] as? String, message)
    }

    func testOnAccentAndAccentOnTintMatchTokenCopy() throws {
        let tokens = try tokens()
        for theme in ["dark", "light"] {
            let colors = try group(tokens, "color", theme)
            let onAccent = theme == "dark" ? ColorTokens.onAccent.dark : ColorTokens.onAccent.light
            let onTint = theme == "dark" ? ColorTokens.accentOnTint.dark : ColorTokens.accentOnTint.light
            XCTAssertEqual(onAccent, colors["on-accent"] as? String, message)
            XCTAssertEqual(onTint, colors["accent-on-tint"] as? String, message)
        }
    }

    /// musicindex ADR 0131 How This Decision Is Checked, mechanical item 1: the label at rest and pressed.
    func testAccentOnTintHasTextContrastInEachStateOnEachTintBackground() throws {
        let tokens = try tokens()
        let look = ColorTokens.TintedButtonLook.glowHeader
        for theme in ["dark", "light"] {
            let colors = try group(tokens, "color", theme)
            let label = theme == "dark" ? ColorTokens.accentOnTint.dark : ColorTokens.accentOnTint.light
            let labelParts = try XCTUnwrap(ColorTokens.components(label))
            let tint = try XCTUnwrap(ColorTokens.components(theme == "dark" ? ColorTokens.accentTint.dark
                                                                             : ColorTokens.accentTint.light))
            for pressed in [false, true] {
                let alpha = look.tintAlpha(base: tint.alpha, pressed: pressed)
                XCTAssertLessThanOrEqual(alpha - tint.alpha, 0.03 + 1e-9,
                    "musicindex ADR 0131 R-ACT-14 item 2: a state tint adds .03 or less to the alpha of accent-tint. "
                    + "Change ColorTokens.TintedButtonLook.stateAlphaStep.")
                XCTAssertEqual(look.labelOpacity(enabled: true, pressed: pressed), 1,
                    "musicindex ADR 0131 R-ACT-14 item 2: a state does not change the opacity of the label. "
                    + "Change ColorTokens.TintedButtonLook.labelOpacity.")
                var surfaces = try ["background", "sidebar", "surface", "surface-raised"].map { name in
                    (name, try XCTUnwrap(colors[name] as? String))
                }
                // Mechanical item 3: the test also uses each tint plate.
                surfaces += ColorTokens.TintedButtonLook.Plate.allCases.map { plate in
                    ("the plate \(plate)", theme == "dark" ? plate.colors.dark : plate.colors.light)
                }
                for (surface, value) in surfaces {
                    let below = try XCTUnwrap(ColorTokens.components(value))
                    func blend(_ top: Double, _ bottom: Double) -> Double { top * alpha + bottom * (1 - alpha) }
                    let fill = (blend(tint.red, below.red), blend(tint.green, below.green),
                                blend(tint.blue, below.blue))
                    let ratio = Self.ratio((labelParts.red, labelParts.green, labelParts.blue), fill)
                    XCTAssertGreaterThanOrEqual(ratio, 4.5,
                        "musicindex ADR 0131 R-ACT-14 item 2: the tinted label \(label) on the \(theme) tint over "
                        + "\(surface), pressed \(pressed), has \(ratio):1. Change ColorTokens.accentOnTint to the "
                        + "accent-on-tint value of tokens.json.")
                }
            }
        }
    }

    /// musicindex ADR 0131 How This Decision Is Checked, mechanical item 2.
    func testTintedButtonHasTintPlateInGlowHeader() throws {
        XCTAssertEqual(ColorTokens.TintedButtonLook.glowHeader.plate, .header,
            "musicindex ADR 0131 R-ACT-14 item 1: a tinted button in a page header with a glow has a tint plate.")
        XCTAssertNil(ColorTokens.TintedButtonLook.plain.plate,
            "musicindex ADR 0131 R-ACT-14 item 6: a tinted button outside a glow header and a row has no tint plate.")
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let header = try String(contentsOf: root.appendingPathComponent("Rainbrook/PageHeaderView.swift"),
                                encoding: .utf8)
        XCTAssertTrue(header.contains(".environment(\\.tintedButtonLook, .glowHeader)"),
            "musicindex ADR 0131 R-ACT-14 item 1: the actions of PageHeaderView use the glowHeader look. "
            + "Set .environment(\\.tintedButtonLook, .glowHeader) on the actions in Rainbrook/PageHeaderView.swift.")
        let style = try String(contentsOf: root.appendingPathComponent("Rainbrook/TokenColor.swift"), encoding: .utf8)
        XCTAssertTrue(style.contains("if let plate = look.plate { Capsule().fill(plate.color) }"),
            "musicindex ADR 0131 R-ACT-14 item 1: TintedButtonStyle draws the plate of "
            + "its look below the tint. Change Rainbrook/TokenColor.swift.")
    }

    /// musicindex ADR 0131 How This Decision Is Checked, mechanical item 3. The system highlights a List row during a
    /// press, and a highlight below the tint gave the Follow label 3.73:1 (agent screenshot, 2026-12-23).
    func testTintedButtonInARowHasTintPlateOfTheRowSurface() throws {
        for plate in [ColorTokens.TintedButtonLook.Plate.groupedRow, .plainRow] {
            XCTAssertEqual(ColorTokens.TintedButtonLook.row(plate).plate, plate)
            for value in [plate.colors.dark, plate.colors.light] {
                XCTAssertEqual(ColorTokens.components(value)?.alpha, 1,
                    "musicindex ADR 0131 R-ACT-14 item 4: the tint plate of a row is opaque.")
            }
        }
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let fix = "musicindex ADR 0131 R-ACT-14 item 4: a tinted button in a List row has a tint plate in the color of "
            + "the row surface. Put the button in FollowableRow of Rainbrook/BrowserPages.swift, with its surface."
        let pages = try String(contentsOf: root.appendingPathComponent("Rainbrook/BrowserPages.swift"), encoding: .utf8)
        XCTAssertTrue(pages.contains(".environment(\\.tintedButtonLook, .row(surface))"), fix)
        // Each other tinted button needs a check of its surface, so the test counts the uses of the style.
        let folder = root.appendingPathComponent("Rainbrook")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        let uses = try files.filter {
            try String(contentsOf: $0, encoding: .utf8).contains(".buttonStyle(.tinted)")
        }.map(\.lastPathComponent)
        XCTAssertEqual(uses, ["BrowserPages.swift"], fix)
    }

    /// musicindex ADR 0130 §Terms: an icon needs 3:1. With the system bordered style, the gray Library icon had 2.99:1
    /// above a red glow and 2.29:1 during a press in the light theme (agent screenshots, 2026-12-23).
    func testEachRoundButtonUsesTheRoundStyle() throws {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let folder = root.appendingPathComponent("Rainbrook")
        var uses: [String: Int] = [:]
        for file in try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            XCTAssertFalse(source.contains(".buttonBorderShape(.circle)"),
                "musicindex ADR 0130 §Terms: the system style dims a round icon during a press. "
                + "Use .buttonStyle(.round) in Rainbrook/\(file.lastPathComponent).")
            let count = source.components(separatedBy: ".buttonStyle(.round)").count - 1
            if count > 0 { uses[file.lastPathComponent] = count }
        }
        XCTAssertEqual(uses, ["PageHeaderView.swift": 1, "BrowserPages.swift": 2],
            "musicindex ADR 0130 §Terms: Shuffle, Follow and Library use .buttonStyle(.round).")
        let style = try String(contentsOf: folder.appendingPathComponent("TokenColor.swift"), encoding: .utf8)
        XCTAssertTrue(style.contains("if let plate = look.plate { Circle().fill(plate.color) }"),
            "musicindex ADR 0130 §Terms: RoundButtonStyle draws the plate of its look. Change Rainbrook/TokenColor.swift.")
    }

    /// The icon colors of `RoundButtonStyle`: the gray and warning colors of the Library states, and the accent.
    func testRoundButtonIconHasIconContrastInEachStateOnEachPlate() throws {
        let look = ColorTokens.TintedButtonLook.glowHeader
        for theme in ["dark", "light"] {
            func parts(_ pair: ColorTokens.Pair) throws -> ColorTokens.Components {
                try XCTUnwrap(ColorTokens.components(theme == "dark" ? pair.dark : pair.light))
            }
            func over(_ top: ColorTokens.Components, _ alpha: Double,
                      _ below: (Double, Double, Double)) -> (Double, Double, Double) {
                (top.red * alpha + below.0 * (1 - alpha), top.green * alpha + below.1 * (1 - alpha),
                 top.blue * alpha + below.2 * (1 - alpha))
            }
            let tint = try parts(ColorTokens.accentTint)
            for plate in ColorTokens.TintedButtonLook.Plate.allCases {
                let surface = try parts(plate.colors)
                for pressed in [false, true] {
                    let fill = over(tint, look.tintAlpha(base: tint.alpha, pressed: pressed),
                                    (surface.red, surface.green, surface.blue))
                    for (name, pair) in [("gray", ColorTokens.textMuted), ("accent", ColorTokens.accent), ("warning", ColorTokens.warning)] {
                        let icon = try parts(pair)
                        let opacity = icon.alpha * look.labelOpacity(enabled: true, pressed: pressed)
                        let ratio = Self.ratio(over(icon, opacity, fill), fill)
                        XCTAssertGreaterThanOrEqual(ratio, 3,
                            "musicindex ADR 0130 §Terms: the \(name) icon on the \(theme) round button, plate \(plate), "
                            + "pressed \(pressed), has \(ratio):1. Change the tint of RoundButtonStyle.")
                    }
                }
            }
        }
    }

    func testBackgroundMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.background.dark, try group(tokens, "color", "dark")["background"] as? String, message)
        XCTAssertEqual(ColorTokens.background.light, try group(tokens, "color", "light")["background"] as? String, message)
    }

    static func ratio(_ first: (Double, Double, Double), _ second: (Double, Double, Double)) -> Double {
        func channel(_ value: Double) -> Double {
            value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        func luminance(_ color: (Double, Double, Double)) -> Double {
            0.2126 * channel(color.0) + 0.7152 * channel(color.1) + 0.0722 * channel(color.2)
        }
        let values = [luminance(first), luminance(second)].sorted()
        return (values[1] + 0.05) / (values[0] + 0.05)
    }

    func testOnAccentLabelHasTextContrastOnAccent() throws {
        for (label, fill) in [(ColorTokens.onAccent.dark, ColorTokens.accent.dark),
                              (ColorTokens.onAccent.light, ColorTokens.accent.light)] {
            let first = try XCTUnwrap(ColorTokens.components(label))
            let second = try XCTUnwrap(ColorTokens.components(fill))
            let ratio = Self.ratio((first.red, first.green, first.blue), (second.red, second.green, second.blue))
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

    /// musicindex ADR 0021 R-ART-4 item 5.
    func testArtRadiusMatchesTokenCopyAndTheRule() throws {
        let values = try group(tokens(), "shape", "art-radius")
        XCTAssertEqual(ColorTokens.artRadiusFraction, try XCTUnwrap(values["fraction-of-edge"] as? Double), message)
        XCTAssertEqual(ColorTokens.artRadiusMinimum, try XCTUnwrap(values["minimum-px"] as? Double), message)
        XCTAssertEqual(ColorTokens.artRadius(edge: 44), 4)
        XCTAssertEqual(ColorTokens.artRadius(edge: 56), 4)
        XCTAssertEqual(ColorTokens.artRadius(edge: 160), 10)
        XCTAssertEqual(ColorTokens.artRadius(edge: 320), 19)
    }

    func testEntityColorsAndTypeDotMatchTokenCopy() throws {
        let tokens = try tokens()
        for (name, pair) in [
            ("feed", ColorTokens.feed), ("track", ColorTokens.track), ("playlist", ColorTokens.playlist),
            ("artist", ColorTokens.artist), ("curator", ColorTokens.curator), ("person", ColorTokens.person),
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
        // musicindex ADR 0158 R-AGREED-2 item 3: a dot with only other roles has the muted text color.
        XCTAssertEqual(ColorTokens.entity(.neutral), ColorTokens.textMuted)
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
