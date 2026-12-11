import Foundation
import XCTest
@testable import RainbrookCore

/// Operator finding 4 of 2026-12-07: the release rows and the track rows used five views and four views, each with
/// its own parts.
final class ItemRowTests: XCTestCase {
    private let owner = "ADR 0044 items 50 to 53: a release row and a track row use LibraryItemLabel in "
        + "Rainbrook/ListControls.swift, through TrackRowLabel or ReleaseRowLabel. "

    private let wrapRule = "ADR 0044 item 51: at an accessibility text size, the title and the second line of "
        + "LibraryItemLabel have no line limit, and the duration is below them on one line. "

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

    /// On 2026-12-11, the largest text size cut the title to "Bo…" and the second line to "Tra…".
    func testRowTextWrapsAtTheAccessibilityTextSizes() throws {
        let label = try XCTUnwrap(sources().first { $0.name == "ListControls.swift" }).text
        XCTAssertTrue(label.contains("var wrapsText: Bool { dynamicTypeSize.isAccessibilitySize }"), wrapRule)
        for text in ["titleText", "subtitleLine.font(.caption)"] {
            XCTAssertTrue(label.contains(text + ".lineLimit(wrapsText ? nil : 1)"), wrapRule + "Correct \(text).")
        }
        for use in ["if wrapsText { durationText.lineLimit(1) }", "if !wrapsText { durationText }"] {
            XCTAssertEqual(label.components(separatedBy: use).count, 2, wrapRule + "Show the duration one time: \(use).")
        }
    }

    /// On 2026-12-11, the button **Follow** at the right broke the name of an artist into "An/ge/ls/Ju/nk". The first
    /// correction then showed "Followi…", because the automatic label style measured only the icon.
    func testTheTwoFollowRowsUseOneStackedLayout() throws {
        let rule = "ADR 0044 item 51: at an accessibility text size, the button Follow is below the row content. "
        let files = try sources()
        let uses = files.flatMap { file in
            Array(repeating: file.name, count: file.text.components(separatedBy: "FollowableRow(follow:").count - 1)
        }
        XCTAssertEqual(uses.sorted(), ["BrowserPages.swift", "SearchView.swift"],
                       rule + "Use FollowableRow for each row that has the button.")
        let pages = try XCTUnwrap(files.first { $0.name == "BrowserPages.swift" }).text
        let layout = try XCTUnwrap(pages.components(separatedBy: "struct FollowableRow").last?
            .components(separatedBy: "\n}\n").first)
        for part in ["let stacks = dynamicTypeSize.isAccessibilitySize", "stacks ? AnyLayout(VStackLayout(",
                     ".padding(.leading, ItemRow.textInset)", ".labelStyle(.titleAndIcon)", ".lineLimit(1)"] {
            XCTAssertTrue(layout.contains(part), rule + "FollowableRow needs \(part).")
        }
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
