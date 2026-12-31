import Foundation
import XCTest
@testable import RainbrookCore

final class GrainTileTests: XCTestCase {
    func testTokenMatchesReferenceVector() throws {
        let tokensURL = try XCTUnwrap(Bundle.module.url(
            forResource: "tokens", withExtension: "json", subdirectory: "Vectors/musicindex-assets"
        ))
        let tokens = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: tokensURL)) as? [String: Any])
        let grain = try XCTUnwrap(tokens["grain"] as? [String: Any])
        let pixels = try XCTUnwrap(GrainTile.pixels(svg: XCTUnwrap(grain["svg"] as? String)))
        XCTAssertEqual(pixels.width, 240)
        XCTAssertEqual(pixels.height, 240)
        let vectorURL = try XCTUnwrap(Bundle.module.url(
            forResource: "grain-rsvg-2.63.4", withExtension: "rgba", subdirectory: "Vectors/grain"
        ))
        let reference = [UInt8](try Data(contentsOf: vectorURL))
        XCTAssertEqual(pixels.rgba.count, reference.count)
        let differences = zip(pixels.rgba, reference).map { abs(Int($0) - Int($1)) }
        let failures = differences.indices.filter { differences[$0] > 2 }
        if failures.count * 100 > reference.count * 2 || (differences.max() ?? 0) > 16,
           let first = failures.first {
            let pixel = first / 4
            XCTFail("Grain vector: \(failures.count) bytes exceed 2, maximum \(differences.max() ?? 0), first pixel (\(pixel % 240), \(pixel / 240)), channel \(first % 4), actual \(pixels.rgba[first]), expected \(reference[first]).")
        }
    }

    /// A faster computation must give the same image (ADR 0041 item 10). FNV-1a of the bytes of 2026-12-31.
    func testGrainBytesStayTheSame() throws {
        let pixels = try XCTUnwrap(GrainTile.pixels(svg: GrainTile.svg))
        let hash = pixels.rgba.reduce(UInt64(1_469_598_103_934_665_603)) { ($0 ^ UInt64($1)) &* 1_099_511_628_211 }
        XCTAssertEqual(hash, 11_968_055_859_310_610_155, "ADR 0041 item 10: the bytes of the grain tile changed.")
    }

    func testMissingTurbulenceReturnsNil() {
        XCTAssertNil(GrainTile.pixels(svg: "<svg width='240' height='240'></svg>"))
    }
}
