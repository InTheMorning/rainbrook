import Foundation
import XCTest
@testable import RainbrookCore

/// Operator finding 4 of 2026-12-07: the release rows and the track rows used five views and four views, each with
/// its own parts.
final class ItemRowTests: XCTestCase {
    private let owner = "ADR 0044 items 50 to 53: a release row and a track row use LibraryItemLabel in "
        + "Rainbrook/ListControls.swift, through TrackRowLabel or ReleaseRowLabel. "

    private func sources() throws -> [(name: String, text: String)] {
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Rainbrook")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".swift") }
        return try names.sorted().map {
            ($0, try String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8))
        }
    }

    func testRowHeightIsOneConstant() throws {
        XCTAssertEqual(ItemRow.height, 56)
        let label = try XCTUnwrap(sources().first { $0.name == "ListControls.swift" }).text
        XCTAssertTrue(label.contains(".frame(minHeight: ItemRow.height)"), owner + "Keep the row height in ItemRow.height.")
    }

    func testNoSecondRowViewDrawsTheRowParts() throws {
        // PageHeaderView shows the large artwork of a page. LiveItemLabel shows a live item, not a release or a track.
        let allowed: [String: Set<String>] = ["BrowserArtwork(": ["PageHeaderView.swift", "LiveView.swift"],
                                             "LibraryStateIcon(": ["BrowserPages.swift"]]
        for part in ["BrowserArtwork(", "LibraryStateIcon(", "PlayTimeText.text("] {
            for source in try sources() where source.name != "ListControls.swift" {
                XCTAssertFalse(
                    source.text.contains(part) && !(allowed[part] ?? []).contains(source.name),
                    owner + "\(source.name) draws \(part) itself. Use the shared label."
                )
            }
        }
    }
}
