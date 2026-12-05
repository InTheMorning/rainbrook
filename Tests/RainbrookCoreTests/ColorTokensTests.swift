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

    func testAccentMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.accent.dark, try group(tokens, "color", "dark")["accent"] as? String, message)
        XCTAssertEqual(ColorTokens.accent.light, try group(tokens, "color", "light")["accent"] as? String, message)
    }

    func testAccentTintMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.accentTint.dark, try group(tokens, "color", "dark")["accent-tint"] as? String, message)
        XCTAssertEqual(ColorTokens.accentTint.light, try group(tokens, "color", "light")["accent-tint"] as? String, message)
    }

    func testDangerMatchesTokenCopy() throws {
        let tokens = try tokens()
        XCTAssertEqual(ColorTokens.danger.dark, try group(tokens, "status", "dark")["danger"] as? String, message)
        XCTAssertEqual(ColorTokens.danger.light, try group(tokens, "status", "light-icon-and-text")["danger"] as? String, message)
    }

    func testEachTokenValueParses() {
        for pair in [ColorTokens.accent, ColorTokens.accentTint, ColorTokens.danger] {
            XCTAssertNotNil(ColorTokens.components(pair.dark), pair.dark)
            XCTAssertNotNil(ColorTokens.components(pair.light), pair.light)
        }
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
