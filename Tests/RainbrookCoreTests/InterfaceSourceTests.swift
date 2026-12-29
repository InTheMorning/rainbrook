import Foundation
import XCTest

/// The app views have no host build, so these tests read their source.
final class InterfaceSourceTests: XCTestCase {
    private func source(_ name: String) throws -> String {
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Rainbrook")
        return try String(contentsOf: directory.appendingPathComponent(name), encoding: .utf8)
    }

    /// The app crashed in `CoverStore` (builds 4.2 and 6.1). The optimizer removed the return to the actor only in the
    /// iOS build, so a Linux test of the store cannot show the data race.
    func testCoreUsesNoCancellationHandlerThatEndsOnADifferentActor() throws {
        let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Rainbrook/Core")
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .filter { $0.hasSuffix(".swift") && $0 != "CancellationHandler.swift" }
        XCTAssertFalse(names.isEmpty)
        for name in names.sorted() {
            let text = try source("Core/\(name)")
            for use in text.components(separatedBy: "withTaskCancellationHandler").dropFirst() {
                // A continuation resumes on the actor that waits for it.
                XCTAssertNotNil(
                    use.range(of: #"^ \{\s*(try )?await withChecked(Throwing)?Continuation"#, options: .regularExpression),
                    "Core/CancellationHandler.swift: \(name) can continue on the wrong actor after "
                        + "withTaskCancellationHandler. Call withCancellationOffActor instead."
                )
            }
        }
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

    /// On 2026-12-29 each second of audio drew the queue again and made an open menu pulse.
    func testRadioPlayerPublishesNoValueThatChangesEachSecond() throws {
        let player = try source("RadioPlayer.swift")
        let radioPlayer = try XCTUnwrap(player.components(separatedBy: "final class RadioPlayer: ObservableObject {").last)
        for name in ["window", "position", "plays"] {
            XCTAssertNil(
                radioPlayer.range(of: "@Published [^\\n]*var \(name)\\b", options: .regularExpression),
                "RadioPlayer.swift: publish \(name) on PlaybackProgress. On RadioPlayer, it draws each list and each open "
                    + "menu again each second."
            )
        }
        XCTAssertTrue(
            try source("PageHeaderView.swift").contains("struct OpenBrowserRoute: Equatable"),
            "PageHeaderView.swift: keep OpenBrowserRoute Equatable. Without it, each new closure in the environment draws "
                + "an open menu again."
        )
    }

    /// On 2026-12-29 a scroll of a queue with 667 rows made each row, because a condition was at the top of the row.
    /// The lists of the Library, of a playlist and of Search had the same defect.
    func testListRowIsOneContainer() throws {
        let rows = [
            ("QueueView.swift", "struct QueueTrackRow: View {", #"if selection\.isActive"#),
            ("ActionMessageViews.swift", "struct LibraryRowFailure: ViewModifier {", "if let actions"),
            ("LibraryView.swift", "struct LibraryArtistRowView: View {", "if selecting"),
            ("LibraryView.swift", "struct LibraryReleaseRow: View {", "if selecting"),
            ("ListControls.swift", "struct LibraryRouteLink<Label: View>: View {", #"if view == \.tiles"#),
            ("SearchView.swift", "var librarySection: some View {", "switch row"),
            ("SearchBrowseView.swift", "struct NewestBrowseList<", #"label\(row\)"#),
        ]
        for (file, declaration, condition) in rows {
            let parts = try source(file).components(separatedBy: declaration)
            XCTAssertEqual(parts.count, 2, "\(file): \(declaration) has a new name. Give the new name to this test.")
            // The text up to the next declaration of a type.
            let body = parts.last?.components(separatedBy: "\nstruct ").first?.components(separatedBy: "\nprivate struct ").first
            XCTAssertNotNil(
                body?.range(of: #"HStack\(spacing: 0\) \{\s*"# + condition, options: .regularExpression),
                "\(file): keep the condition of \(declaration) in one HStack. With a condition or a Group at the top of a "
                    + "row, a List makes each of its rows and not only the visible rows."
            )
        }
    }
}
