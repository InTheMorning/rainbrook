import Foundation
import XCTest
import MusicIndexFFI
@testable import RainbrookCore

/// Operator finding 4 of 2026-12-07: the release rows and the track rows used five views and four views, each with
/// its own parts.
final class ItemRowTests: XCTestCase {
    private let owner = "ADR 0044 items 50 to 53: a release row and a track row use LibraryItemLabel in "
        + "Rainbrook/ListControls.swift, through TrackRowLabel or ReleaseRowLabel. "

    private let wrapRule = "ADR 0044 item 51: at an accessibility text size, the title and the second line of "
        + "LibraryItemLabel have no line limit. A date or a duration can always wrap. "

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
        // musicindex ADR 0141 R-TRACKROW-2 item 2: a track row of one release has a minimum height of 64 points.
        XCTAssertEqual(TrackRowLayout.minHeight(nil), ItemRow.height)
        XCTAssertEqual(TrackRowLayout.minHeight(.manyReleases), ItemRow.height)
        XCTAssertEqual(TrackRowLayout.minHeight(.oneRelease), 64)
        let label = try XCTUnwrap(sources().first { $0.name == "ListControls.swift" }).text
        XCTAssertTrue(label.contains(".frame(minHeight: TrackRowLayout.minHeight(layout))"),
                      owner + "Keep the row height in TrackRowLayout.minHeight.")
    }

    func testRowsAndTilesUseTheDotOfTheCrateLine() throws {
        let label = try XCTUnwrap(sources().first { $0.name == "ListControls.swift" }).text
        XCTAssertTrue(label.contains("if let dot = line?.dot"))
        XCTAssertTrue(label.contains("LinkStateDot(marker: dot.hollow ? .hollow : .filled, color: ColorTokens.entity(dot.color))"))
        XCTAssertEqual(label.components(separatedBy: "\n                rowLines\n").count
                       + label.components(separatedBy: "\n                    rowLines\n").count, 4)
    }

    /// On 2026-12-11, the largest text size cut the title to "Bo…" and the second line to "Tra…".
    func testRowTextWrapsAtTheAccessibilityTextSizes() throws {
        let label = try XCTUnwrap(sources().first { $0.name == "ListControls.swift" }).text
        XCTAssertTrue(label.contains("var wrapsText: Bool { dynamicTypeSize.isAccessibilitySize }"), wrapRule)
        XCTAssertTrue(label.contains(".lineLimit(TrackRowLayout.titleLines(layout, isAccessibilitySize: wrapsText))"),
                      wrapRule + "Correct titleText.")
        XCTAssertTrue(label.contains(".lineLimit(line.lineLimit(isAccessibilitySize: wrapsText, isTile: view == .tiles))"),
                      wrapRule)
        for use in ["if wrapsText, let count = state?.countText", "!(hasColumn && dynamicTypeSize.isAccessibilitySize)"] {
            XCTAssertEqual(label.components(separatedBy: use).count, 2, wrapRule + "Show the count one time.")
        }
    }

    /// On 2026-12-11, the button **Follow** at the right broke the name of an artist into "An/ge/ls/Ju/nk". The first
    /// correction then showed "Followi…", because the automatic label style measured only the icon.
    func testFollowRowsUseOneStackedLayout() throws {
        let rule = "ADR 0044 item 51: at an accessibility text size, the button Follow is below the row content. "
        let files = try sources()
        let uses = files.flatMap { file in
            Array(repeating: file.name, count: file.text.components(separatedBy: "FollowableRow(follow:").count - 1)
        }
        XCTAssertEqual(uses.sorted(), ["BrowserPages.swift", "BrowserPages.swift", "SearchView.swift"],
                       rule + "Use FollowableRow for each row that has the button.")
        let pages = try XCTUnwrap(files.first { $0.name == "BrowserPages.swift" }).text
        let layout = try XCTUnwrap(pages.components(separatedBy: "struct FollowableRow").last?
            .components(separatedBy: "\n}\n").first)
        for part in ["FollowControl.control(isAccessibilitySize: dynamicTypeSize.isAccessibilitySize) == .symbolAndWord",
                     "stacks ? AnyLayout(VStackLayout(", ".padding(.leading, ItemRow.textInset)",
                     ".labelStyle(.titleAndIcon)", ".lineLimit(1)", "BrowserFollowButton(follow: follow, circular: true)"] {
            XCTAssertTrue(layout.contains(part), rule + "FollowableRow needs \(part).")
        }
        XCTAssertTrue(pages.contains(".accessibilityLabel(FollowControl.label(isFollowing: selected))"),
                      rule + "BrowserFollowButton takes its accessibility label from FollowControl.label.")
    }

    /// On 2026-12-12, the button **Follow** with its word cut the name of a label in Search to "Test Recor…".
    func testFollowControlOfARow() {
        let rule = "ADR 0044 item 51, operator choice of 2026-12-12: "
        XCTAssertEqual(FollowControl.control(isAccessibilitySize: false), .symbol,
                       rule + "at a default text size, a row shows the symbol only. Correct FollowControl.control.")
        XCTAssertEqual(FollowControl.control(isAccessibilitySize: true), .symbolAndWord,
                       rule + "at an accessibility text size, the control has its word below the row content.")
        XCTAssertEqual(FollowControl.label(isFollowing: false), "Follow",
                       rule + "the accessibility label stays Follow. Correct FollowControl.label.")
        XCTAssertEqual(FollowControl.label(isFollowing: true), "Following",
                       rule + "the accessibility label stays Following. Correct FollowControl.label.")
        XCTAssertEqual(FollowControl.symbolName(isFollowing: false), "person.badge.plus")
        XCTAssertEqual(FollowControl.symbolName(isFollowing: true), "person.fill")
    }

    /// On 2026-12-11, the plus and the check mark of one list were 13 points apart.
    func testStateIconsOfAListHaveOneColumn() throws {
        let rule = "ADR 0044 items 15 and 51: each state icon of a list is at the same horizontal position. "
        let files = try sources()
        let text = try XCTUnwrap(files.first { $0.name == "ListControls.swift" }).text
        let icon = try XCTUnwrap(text.components(separatedBy: "struct LibraryStateIcon: View {").last?
            .components(separatedBy: "\n}\n").first)
        XCTAssertTrue(icon.contains(".frame(width: hasFrame ? columnWidth : nil)"), rule)
        XCTAssertTrue(icon.contains("Color.clear.frame(width: columnWidth, height: 44)"), rule)
        for part in ["label: { content.contentShape(Rectangle()) }", "} else { content }", "let hasFrame = hasColumn || tap != nil"] {
            XCTAssertTrue(icon.contains(part), rule + "Use the same content with a tap and with no tap.")
        }
        let count = try XCTUnwrap(icon.range(of: "Text(count)")?.lowerBound)
        let picture = try XCTUnwrap(icon.range(of: "LibraryStatePicture(")?.lowerBound)
        XCTAssertLessThan(count, picture, rule + "Keep the count at the left of the ring.")
        XCTAssertTrue(text.contains("hasColumn: view == .rows"), rule)
        XCTAssertTrue(text.contains("Spacer(minLength: 0)\n                stateIcons"), rule)
    }

    /// On 2026-12-11, **In your Library** of Search had a track row with **More** and release rows with the arrow of a
    /// link. Their icons were 30 points apart.
    func testLinkRowsOfAListWithMoreKeepTheIconColumn() throws {
        let rule = "ADR 0044 item 15: each state icon of a list is at the same horizontal position. "
        let files = try sources()
        let controls = try XCTUnwrap(files.first { $0.name == "ListControls.swift" }).text
        for part in [".frame(width: MoreButton.width, alignment: .trailing)",
                     ".navigationLinkIndicatorVisibility(drawsArrow ? .hidden : .automatic)"] {
            XCTAssertTrue(controls.contains(part), rule + "Give the arrow of RowLink the width of More.")
        }
        XCTAssertTrue(controls.contains("RowLink(route: route, label: label)"), rule + "Use RowLink in LibraryRouteLink.")
        let search = try XCTUnwrap(files.first { $0.name == "SearchView.swift" }).text
        XCTAssertTrue(search.contains(".moreColumn()"), rule + "Tell the Search list that it has More.")
        XCTAssertTrue(search.contains("RowLink(route: row.target.route"), rule + "Use RowLink for a Search result.")
    }

    /// On 2026-12-11, the check mark of a Search row, a browse row, an artist page row, a queue row and a release row of
    /// the Library had no tap, because those rows gave no **More**.
    func testStateIconOfEachRowOpensTheMoreSheet() throws {
        let rule = "ADR 0044 items 15 and 45: a tap on a state icon of a Library item opens the More sheet of its row. "
        let files = try sources()
        let text = { (name: String) in try XCTUnwrap(files.first { $0.name == name }).text }
        let controls = try text("ListControls.swift")
        let trackRow = try XCTUnwrap(controls.components(separatedBy: "struct TrackRowLabel: View {").last?
            .components(separatedBy: "\n}\n").first)
        XCTAssertTrue(trackRow.contains("TrackStateControl(trackGuid:"), rule + "Use the shared track control.")
        for declaration in ["TrackStateControl<Content: View>", "ReleaseRowLabel"] {
            let label = try XCTUnwrap(controls.components(separatedBy: "struct \(declaration): View {").last?
                .components(separatedBy: "\n}\n").first)
            XCTAssertTrue(label.contains(".rowMoreSheet(for: moreItem, isPresented: $showingMore)")
                          && label.contains("case .more: if let more { more() } else { showingMore = true }"),
                          rule + "\(declaration) must open its sheet when the row gives no More.")
        }
        let library = try text("LibraryView.swift")
        XCTAssertEqual(library.components(separatedBy: "case .more: showingMore = true").count, 3,
                       rule + "Open the sheet from LibraryReleaseRow and LibraryTrackRow.")
        for file in files where file.text.contains(" TrackRowLabel(") || file.text.contains(" ReleaseRowLabel(") {
            // SearchView.swift and LibraryView.swift put the modifier on the screen that holds the rows of the file.
            let holders = ["SearchBrowseView.swift": "SearchView.swift", "LibraryNewView.swift": "LibraryView.swift"]
            let screen = try holders[file.name].map(text) ?? file.text
            XCTAssertTrue(screen.contains(".libraryRowActions(player: player)"),
                          rule + "Add .libraryRowActions(player:) to the screen of \(file.name).")
        }
    }

    func testClearedMessageKeepsItsDownloadsUntilUndoOperates() {
        var pills = UndoPills()
        let data = ActionMessage.Undo.download(trackGuids: ["t"])
        _ = pills.removed(Removal(item: .download, title: "T", count: 1), undo: data, time: .usual, nowMs: 0)
        XCTAssertEqual(pills.clock(nowMs: 10_000), [])
        XCTAssertNil(pills.view.pill)
        XCTAssertEqual(pills.undo(number: 1, nowMs: 20_000), [.putBack(data)])
    }
    /// musicindex ADR 0141 §How This Decision Is Checked, mechanical check 1 (R-TRACKROW-1 items 1 and 2). Before
    /// Rainbrook 6725350, the artwork and the title moved approximately 25 points to the right from row 10.
    func testNumberColumnHasTheWidthOfTwoDigitsOrMore() {
        let rule = "musicindex ADR 0141 R-TRACKROW-1: the number column has the width of two digits, and a number of "
            + "three or more digits makes it wider. Correct NumberColumn.widestText in Rainbrook/Core/ItemRow.swift."
        XCTAssertEqual(NumberColumn.widestText(1...9), "00", rule)
        XCTAssertEqual(NumberColumn.widestText(1...12), "00", rule)
        XCTAssertEqual(NumberColumn.widestText(1...120), "000", rule)
        XCTAssertNil(NumberColumn.widestText([Int]()), rule)
    }

    func testTrackRowTitleAndNumberFollowTheLayout() throws {
        XCTAssertEqual(TrackRowLayout.titleLines(.oneRelease), 2)
        XCTAssertEqual(TrackRowLayout.titleLines(.manyReleases), 2)
        XCTAssertEqual(TrackRowLayout.titleLines(nil), 1)
        let label = try XCTUnwrap(sources().first { $0.name == "ListControls.swift" }).text
        XCTAssertTrue(label.contains("if let number = shownNumber { numberColumn(number) }"))
        XCTAssertTrue(label.contains("TrackRowLayout.showsNumber(layout) ? number : nil"))
    }

    func testEpisodeLayoutHasNoNumber() {
        XCTAssertEqual(TrackRowLayout.coverSize(.episode), 54)
        XCTAssertEqual(TrackRowLayout.titleLines(.episode), 2)
        XCTAssertNil(TrackRowLayout.titleLines(.episode, isAccessibilitySize: true))
        XCTAssertFalse(TrackRowLayout.showsNumber(.episode))
        XCTAssertTrue(TrackRowLayout.showsNumber(.oneRelease))
    }

    func testSearchAndBrowseUseTheEpisodeLayout() {
        let target = SearchListRowTarget.episode(feedGuid: "show", trackGuid: "episode", title: "Episode")
        XCTAssertEqual(target.trackLayout, .episode)
        XCTAssertNil(SearchListRowTarget.track(feedGuid: "album", trackGuid: "song", title: "Song").trackLayout)
        XCTAssertEqual(TrackRowLayout.feedPage(kind: .release, group: .podcast), .episode)
        XCTAssertEqual(TrackRowLayout.feedPage(kind: .release, group: .music), .oneRelease)
        XCTAssertEqual(TrackRowLayout.feedPage(kind: .publicPlaylist, group: .podcast), .manyReleases)
    }

    /// On 2026-12-24, a tap on the state icon of the player added the song or stopped its download at once.
    func testStateIconOfThePlayerOpensAMenuInEachState() throws {
        let add: [TrackRowAction] = [.addToLibrary, .addToPlaylist, .download]
        let kept: [TrackRowAction] = [.removeFromLibrary, .addToPlaylist, .download]
        let downloaded: [TrackRowAction] = [.removeFromLibrary, .addToPlaylist, .removeDownload]
        let expected: [(LibraryItemState, [TrackRowAction])] = [
            (.notInLibrary, add), (.inLibrary, kept), (.failed, kept),
            (.queued, downloaded), (.downloading(fraction: 0.5), downloaded), (.downloaded, downloaded)
        ]
        for (state, actions) in expected {
            let menu = trackRowActions(input: TrackRowInput(
                playBlock: nil, place: .player, state: state, selecting: false, playable: true, privateFeed: false, hasGuids: false
            ), language: "en").menu
            XCTAssertEqual(menu.map(\.action), actions, "musicindex ADR 0179 R-LIBRARY-6: \(state)")
            XCTAssertEqual(playerItemTap(state: state), .more)
        }
        let files = try sources()
        let menu = try XCTUnwrap(files.first { $0.name == "PlayerStateMenu.swift" }).text
        XCTAssertTrue(menu.contains("place: .player") && !menu.contains("libraryItemTap"),
                      "ADR 0058 item 51: the state icon of the player opens the menu of the crate in each state.")
        let player = try XCTUnwrap(files.first { $0.name == "PlayerView.swift" }).text
        XCTAssertFalse(player.contains("TrackStateControl("), "ADR 0058 item 51: use PlayerStateMenu in the player.")
    }

    func testTrackInformationUsesTheMenuAndHasNoSwipeAction() {
        XCTAssertEqual(SlideGlyph.forAction(.information, isPrivate: false).glyph, .symbol("info.circle"))
        XCTAssertNil(MoreAction(.information))
        for place in [TrackRowPlace.list, .new, .playlist, .upNext] {
            let actions = trackRowActions(input: TrackRowInput(playBlock: nil, place: place, state: .inLibrary,
                                                              selecting: false, playable: true,
                                                              privateFeed: false, hasGuids: true), language: "en")
            XCTAssertEqual(Array(actions.menu.map(\.action).suffix(2)), [.information, .report])
            XCTAssertFalse((actions.leading + actions.trailing).map(\.action).contains(.information))
            XCTAssertNotEqual(actions.leadingFull, .information)
            XCTAssertNotEqual(actions.trailingFull, .information)
            if place == .new {
                let newRow = TrackRowActions.newRow(menu: actions.menu)
                XCTAssertEqual(newRow.menu, actions.menu)
                XCTAssertFalse(newRow.trailing.map(\.action).contains(.information))
                XCTAssertNotEqual(newRow.trailingFull, .information)
            }
        }
    }

    func testPrivateTracksAndRowsWithoutTwoGUIDsHaveNoInformationAction() {
        XCTAssertNil(TrackInformationSubject(feedGuid: "private:feed", trackGuid: "t", group: .music))
        XCTAssertNil(TrackInformationSubject(feedGuid: "f", trackGuid: "", group: .music))
        XCTAssertNil(TrackInformationSubject(feedGuid: nil, trackGuid: "t", group: .music))
        for (privateFeed, hasGuids) in [(true, true), (false, false)] {
            let actions = trackRowActions(input: TrackRowInput(playBlock: nil, place: .list, state: .inLibrary,
                                                              selecting: false, playable: true,
                                                              privateFeed: privateFeed, hasGuids: hasGuids), language: "en")
            XCTAssertFalse(actions.menu.map(\.action).contains(.information))
        }
    }

    func testThePlayingRowHasTheFeedAndTheTrackOfTheQueueItem() {
        let playing = PlayingTrack(QueueItem(group: .podcast, feedGuid: "show", trackGuid: "1", title: "Episode",
                                             audioURL: URL(string: "https://example.org/1")!))
        XCTAssertTrue(playing.isRow(feedGuid: "show", trackGuid: "1"))
        XCTAssertFalse(playing.isRow(feedGuid: "other show", trackGuid: "1"))
        XCTAssertFalse(playing.isRow(feedGuid: "show", trackGuid: "2"))
        XCTAssertFalse(playing.isRow(feedGuid: nil, trackGuid: nil))
    }

    /// musicindex ADR 0179 R-LIBRARY-1 item 1: a release and a track have a state icon, also in the segment New.
    func testOnlyAReleaseAndATrackOfNewHaveALibraryItem() {
        func row(_ kind: NewRowKind, page: FeedPageKind, track: String? = nil) -> NewRow {
            NewRow(isExplicit: false, id: "r", kind: kind, title: "T", subtitle: "S", imageUrl: nil, newCount: 1,
                   foundAt: 0, accessibilityLabel: "T",
                   pageOpen: .open(kind: page, feedGuid: "f", trackGuid: track, group: .music), menu: [])
        }
        XCTAssertEqual(row(.release, page: .release).libraryAdd, .releaseFeed(feedGuid: "f", group: .music))
        XCTAssertEqual(row(.track, page: .release, track: "t").libraryAdd,
                       .track(feedGuid: "f", trackGuid: "t", group: .music))
        XCTAssertNil(row(.playlist, page: .publicPlaylist).libraryAdd)
        XCTAssertNil(row(.curator, page: .curator).libraryAdd)
    }

    func testNoSecondRowViewDrawsTheRowParts() throws {
        // PageHeaderView shows page artwork. Live items and stations have their own rows. Artwork.swift holds
        // EntityArtworkView, which draws one cover or the placeholder with BrowserArtwork. A song of an episode is not
        // a track row: it has a start time, and it has no state icon (ADR 0035 §The songs of an episode item 13).
        let allowed: [String: Set<String>] = ["BrowserArtwork(": ["Artwork.swift", "PageHeaderView.swift", "LiveView.swift",
                                                                 "StationsSection.swift", "InformationSheet.swift",
                                                                 "EpisodeSongSheet.swift"],
                                             "LibraryStatePicture(": ["BrowserPages.swift"],
                                             "LibraryStateIcon(": ["PlayerStateMenu.swift"]]
        for part in ["BrowserArtwork(", "LibraryStateIcon(", "LibraryStatePicture(", "playTimeText("] {
            for source in try sources() where source.name != "ListControls.swift" {
                XCTAssertFalse(
                    source.text.contains(part) && !(allowed[part] ?? []).contains(source.name),
                    owner + "\(source.name) draws \(part) itself. Use the shared label."
                )
            }
        }
    }
}
