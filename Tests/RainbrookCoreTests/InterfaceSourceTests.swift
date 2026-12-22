import Foundation
import XCTest

/// The app views have no host build, so these tests read their source.
final class InterfaceSourceTests: XCTestCase {
    private func source(_ name: String) throws -> String {
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Rainbrook")
        return try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
    }

    func testLibraryRefreshesThePrivateFeedsInEachSegment() throws {
        let library = try source("LibraryView.swift")
        let view = try XCTUnwrap(library.components(separatedBy: "private struct LibraryPodcastsList").first)
        XCTAssertTrue(
            view.contains(".task { await library.refreshPrivateFeeds() }"),
            "musicindex ADR 0124 R-PRIVATE-2 item 3: call refreshPrivateFeeds() when LibraryView opens, not in one segment."
        )
        XCTAssertTrue(
            view.contains(".refreshable { await library.refreshPrivateFeeds() }"),
            "musicindex ADR 0124 R-PRIVATE-2 item 3: give each Library segment the pull to refresh of the private feeds."
        )
        // An inner refreshable action replaces the action of LibraryView.
        for (name, text) in [("LibraryView.swift", library), ("PlaylistsView.swift", try source("PlaylistsView.swift"))] {
            for action in text.components(separatedBy: ".refreshable {").dropFirst() {
                XCTAssertTrue(
                    action.prefix(120).contains("refreshPrivateFeeds()"),
                    "musicindex ADR 0124 R-PRIVATE-2 item 3: a pull to refresh in \(name) must call refreshPrivateFeeds()."
                )
            }
        }
    }

    func testMoreSheetShowsCopyRSSURLAfterAddToPlaylist() throws {
        let sheet = try source("MoreSheet.swift")
        let playlist = try XCTUnwrap(sheet.range(of: "Button(\"Add to Playlist…\")"))
        let copy = try XCTUnwrap(sheet.range(of: "Button(PrivateFeedText.copyURL)"))
        XCTAssertFalse(
            copy.lowerBound < playlist.upperBound || sheet[playlist.upperBound..<copy.lowerBound].contains("Button("),
            "ADR 0045 item 18: put Copy RSS URL directly after Add to Playlist… in MoreSheet."
        )
    }

    func testStationsFooterGivesTheTwoActions() throws {
        let footer = try XCTUnwrap(try source("StationsSection.swift").components(separatedBy: "} footer: {").dropFirst().first)
        XCTAssertTrue(
            footer.contains("A tap on a station plays it. The more button edits it."),
            "ADR 0058 item 7: show this text in the footer of Stations."
        )
    }
}
