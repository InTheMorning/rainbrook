import Foundation
import XCTest
@testable import RainbrookCore

final class LiveDotStyleTests: XCTestCase {
    func testStyleValuesMatchTokenCopy() throws {
        let url = try XCTUnwrap(
            Bundle.module.url(
                forResource: "tokens",
                withExtension: "json",
                subdirectory: "Vectors/musicindex-assets"
            )
        )
        let data = try Data(contentsOf: url)
        let tokens = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let entity = try XCTUnwrap(tokens["entity"] as? [String: Any])
        let dark = try XCTUnwrap(entity["dark"] as? [String: Any])
        let light = try XCTUnwrap(entity["light"] as? [String: Any])
        let shape = try XCTUnwrap(tokens["shape"] as? [String: Any])
        let typeDot = try XCTUnwrap(shape["type-dot"] as? [String: Any])

        XCTAssertEqual(
            LiveDotStyle.sizePoints,
            try XCTUnwrap(typeDot["size-px"] as? Double),
            "musicindex ADR 0032 R-DOT-2: change LiveDotStyle.swift to match tokens.json."
        )
        XCTAssertEqual(
            LiveDotStyle.darkHex,
            try XCTUnwrap(dark["live"] as? String),
            "musicindex ADR 0032 R-DOT-2: change LiveDotStyle.swift to match tokens.json."
        )
        XCTAssertEqual(
            LiveDotStyle.lightHex,
            try XCTUnwrap(light["live"] as? String),
            "musicindex ADR 0032 R-DOT-2: change LiveDotStyle.swift to match tokens.json."
        )
    }

    func testRGBParsesSixDigitHexValue() throws {
        let components = try XCTUnwrap(LiveDotStyle.rgb("#ff453a"))

        XCTAssertEqual(components.red, 1)
        XCTAssertEqual(components.green, 69.0 / 255.0, accuracy: 0.000_001)
        XCTAssertEqual(components.blue, 58.0 / 255.0, accuracy: 0.000_001)
    }

    func testRGBRejectsOtherHexForms() {
        XCTAssertNil(LiveDotStyle.rgb("ff453a"))
        XCTAssertNil(LiveDotStyle.rgb("#ff45"))
    }
}
