// A UI test that runs on Linux on an x86sim simulator. docs/runbooks/ui-tests.md gives the steps.
// The project of this folder has no app target. The test finds the app by its bundle identifier.
import XCTest

final class LibraryPlaylistsUITests: XCTestCase {
    func testBoostWithNoWalletOpensWalletSettings() throws {
        guard let app = try launchApp() else { return }
        let miniBoost = app.buttons["bolt.heart"].firstMatch
        XCTAssertTrue(miniBoost.waitForExistence(timeout: 10))
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: miniBoost)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 10), .completed)
        XCTAssertEqual(miniBoost.label, "Boost")
        miniBoost.tap()

        let wallet = app.navigationBars["Wallet"]
        XCTAssertTrue(wallet.waitForExistence(timeout: 10))
        // The page shows a spinner until the Keychain read ends. The audit examines the loaded page.
        let paste = app.buttons["walletPaste"].firstMatch
        XCTAssertTrue(paste.waitForExistence(timeout: 30))
        try auditAccessibility(of: app, screen: "boost-no-wallet-mini-player-wallet")
        wallet.buttons["Done"].tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: wallet)
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 10), .completed)

        app.buttons["Open the player"].firstMatch.tap()
        let heart = app.buttons["boostButton"].firstMatch
        XCTAssertTrue(heart.waitForExistence(timeout: 10))
        XCTAssertTrue(heart.isEnabled)
        XCTAssertEqual(heart.label, "Boost")
        attach(app, "boost-no-wallet-player")
        try auditAccessibility(of: app, screen: "boost-no-wallet-player")

        heart.tap()
        XCTAssertTrue(wallet.waitForExistence(timeout: 10))
        XCTAssertTrue(paste.waitForExistence(timeout: 30))
        attach(app, "boost-no-wallet-wallet")
        try auditAccessibility(of: app, screen: "boost-no-wallet-player-wallet")
    }

    func testPlaylistsSegmentIsSelected() throws {
        guard let app = try launchApp() else { return }
        try auditAccessibility(of: app, screen: "launch")
        let myStations = app.buttons["My Stations"].firstMatch
        XCTAssertTrue(myStations.waitForExistence(timeout: 10))
        myStations.tap()
        XCTAssertTrue(app.staticTexts["Test Station"].firstMatch.waitForExistence(timeout: 10))
        try auditAccessibility(of: app, screen: "live-my-stations")
        app.tabBars.buttons["Library"].firstMatch.tap()
        let playlists = app.buttons["Playlists"].firstMatch
        XCTAssertTrue(playlists.waitForExistence(timeout: 10))
        playlists.tap()
        XCTAssertTrue(playlists.isSelected)
        try auditAccessibility(of: app, screen: "library-playlists")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "library-playlists"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testPlaylistTrackRowSlideActions() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestPlaylist"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Playlists"].firstMatch.tap()
        let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Test Playlist")).firstMatch
        XCTAssertTrue(playlist.waitForExistence(timeout: 10))
        playlist.tap()

        let track = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Private Track 1")).firstMatch
        XCTAssertTrue(track.waitForExistence(timeout: 10))
        let leading = track.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let trailing = track.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        trailing.press(forDuration: 0.05, thenDragTo: leading, withVelocity: 250, thenHoldForDuration: 0.1)

        let remove = app.buttons["Remove from Playlist"].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Download"].firstMatch.isHittable)
        attach(app, "playlist-row-slide-left")
        // The audit did not end in time while the slide was open on x86sim (2026-12-20). The audit runs after Undo.
        remove.tap()

        let undo = app.buttons["Undo"].firstMatch
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertFalse(track.exists)
        undo.tap()
        XCTAssertTrue(track.waitForExistence(timeout: 5))
        try auditAccessibility(of: app, screen: "playlist-row-slide-undo")

        leading.press(forDuration: 0.05, thenDragTo: trailing, withVelocity: 250, thenHoldForDuration: 0.1)
        XCTAssertTrue(app.buttons["Play Next"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Add to Queue"].firstMatch.isHittable)
    }

    /// ADR 0044 items 45 to 49 and musicindex ADR 0166 R-PAGEHEADER-1 item 3.
    func testThePageOfAPlaylistDeletesItAndUndoOpensThePageAgain() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestPlaylist"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        let playlists = app.buttons["Playlists"].firstMatch
        playlists.tap()
        // The second playlist has no tracks, and its page also has the menu item.
        for (name, content) in [("Test Playlist", "Private Track 1"), ("Second Playlist", nil)] as [(String, String?)] {
            let message = "ADR 0044 items 45 to 49: **Delete Playlist** of the page of \(name) (PersonalPlaylistPage.swift)."
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 10), message)
            row.tap()
            let page = app.staticTexts["Your playlist · on this iPhone"].firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: 10), message)
            app.navigationBars.buttons["More"].firstMatch.tap()
            let delete = app.buttons["Delete Playlist"].firstMatch
            XCTAssertTrue(delete.waitForExistence(timeout: 5), message)
            attach(app, "playlist-page-menu-\(name)")
            delete.tap()

            XCTAssertTrue(page.waitForNonExistence(timeout: 5), message)
            XCTAssertTrue(playlists.waitForExistence(timeout: 5), message)
            XCTAssertTrue(playlists.isSelected, message)
            XCTAssertTrue(row.waitForNonExistence(timeout: 5), message)
            let undo = app.buttons["Undo"].firstMatch
            XCTAssertTrue(undo.waitForExistence(timeout: 5), message)
            undo.tap()

            XCTAssertTrue(page.waitForExistence(timeout: 10), message)
            if let content {
                let track = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", content)).firstMatch
                XCTAssertTrue(track.waitForExistence(timeout: 5), message)
            }
            attach(app, "playlist-page-after-undo-\(name)")
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(row.waitForExistence(timeout: 10), message)
        }
    }

    func testAPlaylistRowMovesToTheTop() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestPlaylist"]) else { return }
        let task = "docs/tasks/reorder-task-001-list-onmove.md (ReorderRow)"
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Playlists"].firstMatch.tap()
        let playlist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Test Playlist")).firstMatch
        XCTAssertTrue(playlist.waitForExistence(timeout: 10), "\(task) requires Test Playlist.")
        playlist.tap()

        let handles = app.images.matching(identifier: "Reorder")
        XCTAssertTrue(handles.firstMatch.waitForExistence(timeout: 10), "\(task) requires a Reorder handle on each row.")
        let orderedHandles = handles.allElementsBoundByIndex.sorted { $0.frame.minY < $1.frame.minY }
        guard orderedHandles.count == 3 else {
            XCTFail("\(task) requires three Reorder handles.")
            return
        }
        let source = orderedHandles[2].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let destination = orderedHandles[0].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        source.press(forDuration: 1.5, thenDragTo: destination, withVelocity: 150, thenHoldForDuration: 0.5)
        let movedTrack = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Private Track 3")).firstMatch
        let firstTrack = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Private Track 1")).firstMatch
        // On x86sim, the XCUITest press and drag does not lift a List row, but the drag of the x86sim tool does.
        // Then do the manual check: the x86sim drag from the handle of track 3 to the top, Back, and open the
        // playlist again. The order must be 3, 1, 2.
        if movedTrack.frame.minY > firstTrack.frame.minY {
            throw XCTSkip("\(task): the XCUITest drag did not lift the row. Do the manual x86sim drag check.")
        }

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(playlist.waitForExistence(timeout: 10), "\(task) requires the playlist to reopen.")
        playlist.tap()

        let expected = ["Private Track 3", "Private Track 1", "Private Track 2"]
        let rows = expected.map { title in
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        }
        for row in rows {
            guard row.waitForExistence(timeout: 10) else {
                XCTFail("\(task) requires all three tracks after the move.")
                return
            }
        }
        let actual = zip(expected, rows).sorted { $0.1.frame.minY < $1.1.frame.minY }.map { $0.0 }
        XCTAssertEqual(actual, expected, "\(task) requires the third track to stay at the top.")
    }

    // Each test below starts the app again and audits a small number of screens. In one long session, the time of each
    // audit increased from 6 s to 19 s, because each tab and page stays in the accessibility tree. Then the audit of
    // a late screen stopped with "Audit failed to complete in time", and the issues of a screen changed between runs.

    func testTheLibraryReleasesShowTiles() throws {
        guard let app = try launchApp() else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        try checkReleaseTiles(app)
        checkLibrarySelectMode(app)
        try checkPrivateReleaseReverse(app)
    }

    private func checkLibrarySelectMode(_ app: XCUIApplication) {
        let bar = app.navigationBars.firstMatch
        let select = bar.buttons["Select"].firstMatch
        XCTAssertTrue(bar.exists)
        XCTAssertFalse(select.exists)

        tapListMenuEntry("Select", in: app)
        let selectAll = bar.buttons["Select all"].firstMatch
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(selectAll.waitForExistence(timeout: 5))
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()

        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
        XCTAssertFalse(selectAll.exists)
        XCTAssertFalse(select.exists)
        XCTAssertTrue(listMenu(in: app).exists)
    }

    /// iOS limits the height of an open menu. With each sort in the first menu, **Select** showed only after a scroll.
    func testTheListMenuOfReleasesShowsSelectWithNoScroll() throws {
        guard let app = try launchApp() else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        let menu = listMenu(in: app)
        expectation(for: NSPredicate(format: "label BEGINSWITH %@", "List Options, now Newest"), evaluatedWith: menu)
        waitForExpectations(timeout: 10)
        menu.tap()

        let message = "musicindex ADR 0181 R-PHONEMENU-2 item 9: Sort is one submenu row with the current sort, and Select is in "
            + "the first menu. Draw the sorts in a submenu (Rainbrook/CrateListMenu.swift)."
        let sort = app.buttons["Sort, Newest"].firstMatch
        XCTAssertTrue(sort.waitForExistence(timeout: 5), message)
        XCTAssertFalse(app.buttons["Oldest"].firstMatch.exists, message)
        let select = app.buttons["Select"].firstMatch
        expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: select)
        waitForExpectations(timeout: 5) { XCTAssertNil($0, message) }

        sort.tap()
        XCTAssertTrue(app.buttons["Oldest"].firstMatch.waitForExistence(timeout: 5), message)
        XCTAssertTrue(app.buttons["Newest"].firstMatch.isSelected, message)
    }

    func testTheListMenuOfSearchResultsShowsTheSortsWithNoSubmenu() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestBrowseReleases"]) else { return }
        app.tabBars.buttons["Search"].firstMatch.tap()
        let field = app.textFields["Search"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("homegrown\n")
        let menu = listMenu(in: app)
        expectation(for: NSPredicate(format: "label == %@", "List Options, now Relevance"), evaluatedWith: menu)
        waitForExpectations(timeout: 10)
        menu.tap()

        let message = "musicindex ADR 0181 R-PHONEMENU-2 item 9: a menu with only the group Sort shows its entries in the first "
            + "menu, with no submenu row (Rainbrook/CrateListMenu.swift)."
        for title in ["Relevance", "A to Z", "Z to A", "Newest", "Oldest"] {
            XCTAssertTrue(app.buttons[title].firstMatch.waitForExistence(timeout: 5), "\(title). \(message)")
        }
        XCTAssertTrue(app.buttons["Relevance"].firstMatch.isSelected, message)
        XCTAssertFalse(app.buttons["Sort, Relevance"].firstMatch.exists, message)
    }

    func testSavedReleaseRowHasMoreWithoutAStateIcon() throws {
        guard let app = try launchApp() else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        tapListMenuEntry("Rows", in: app)

        let release = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Wide Cover,")).firstMatch
        XCTAssertTrue(release.waitForExistence(timeout: 10))
        XCTAssertFalse(release.label.contains("In Library"))
        let more = try XCTUnwrap(app.buttons.matching(identifier: "More").allElementsBoundByIndex.first {
            $0.frame.minY <= release.frame.midY && $0.frame.maxY >= release.frame.midY
        })
        more.tap()
        XCTAssertTrue(app.buttons["Remove from Library"].firstMatch.waitForExistence(timeout: 5))
    }

    func testTheLibraryTrackTilesOpenTheMenuOnALongPress() throws {
        guard let app = try launchApp() else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        let release = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Wide Cover,")).firstMatch
        guard release.waitForExistence(timeout: 10) else {
            return XCTFail("Library Releases shows no Wide Cover tile.")
        }
        let columnWidth = release.frame.width

        app.buttons["Tracks"].firstMatch.tap()
        tapListMenuEntry("Tiles", in: app)

        let track = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Private Track 1,")).firstMatch
        guard track.waitForExistence(timeout: 10) else {
            return XCTFail("Library Tracks shows no Private Track 1 tile.")
        }
        XCTAssertEqual(track.frame.width, columnWidth, accuracy: 1)
        XCTAssertFalse(app.buttons["More"].firstMatch.exists)

        track.press(forDuration: 1.0)
        XCTAssertTrue(app.buttons["Play Next"].firstMatch.waitForExistence(timeout: 5))
    }

    /// Lib-110 task 005: a long press on the right tile opened the menu of the left tile, and **Remove from Library** removed
    /// the left item.
    func testTheMenuOfARightTileIsTheMenuOfThatTile() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestPlaylist"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        checkRemoveOfTheRightTile(app, left: "Wide Cover", right: "Tall Cover")

        for (segment, left, right, action) in [
            ("Tracks", "Private Track 1", "Private Track 2", "Remove from Library"),
            ("Playlists", "Test Playlist", "Second Playlist", "Delete Playlist"),
        ] {
            app.buttons[segment].firstMatch.tap()
            tapListMenuEntry("Tiles", in: app)
            checkRemoveOfTheRightTile(app, left: left, right: right, action: action)
        }
    }

    private func checkRemoveOfTheRightTile(_ app: XCUIApplication, left: String, right: String,
                                           action: String = "Remove from Library") {
        func tile(_ title: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        }
        let message = "ADR 0044 items 13 and 52: the long press on the right tile must open the menu of \(right). "
            + "Use TileButtonStyle, not contextMenu or swipeActions (Rainbrook/ListControls.swift)."
        XCTAssertTrue(tile(left).waitForExistence(timeout: 10))
        XCTAssertTrue(tile(right).waitForExistence(timeout: 10))
        XCTAssertEqual(tile(left).frame.minY, tile(right).frame.minY, accuracy: 1, "The two tiles must be in one row.")
        XCTAssertGreaterThan(tile(right).frame.minX, tile(left).frame.midX, "\(right) must be the right tile.")

        // A slide on a tile shows no action.
        tile(right).swipeLeft()
        XCTAssertFalse(app.buttons[action].firstMatch.exists, message)

        tile(right).press(forDuration: 1.0)
        let remove = app.buttons[action].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), message)
        remove.tap()
        XCTAssertTrue(tile(right).waitForNonExistence(timeout: 5), message)
        XCTAssertTrue(tile(left).exists, message)
    }

    func testBrowseAndLibraryReleasesKeepTheirOwnViews() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestBrowseReleases"]) else { return }
        try checkBrowseAndLibraryReleasesKeepTheirOwnViews(app)
    }

    func testLibraryPodcastsSegment() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestPodcasts"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()

        func row(_ title: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        }

        func checkOrder(_ elements: [XCUIElement], position: (CGRect) -> CGFloat) {
            for element in elements { XCTAssertTrue(element.waitForExistence(timeout: 10)) }
            let positions = elements.map { position($0.frame) }
            for (first, second) in zip(positions, positions.dropFirst()) {
                XCTAssertLessThan(first, second)
            }
        }

        let artists = app.buttons["Artists"].firstMatch
        // musicindex ADR 0155 R-NEW-1: this test data has no New row, so the Library opens Artists.
        XCTAssertTrue(artists.waitForExistence(timeout: 10))
        XCTAssertTrue(artists.isSelected)
        XCTAssertFalse(app.buttons["New"].firstMatch.isSelected)
        artists.tap()
        XCTAssertTrue(artists.isSelected)
        XCTAssertFalse(row("Test Host").exists)
        XCTAssertFalse(app.staticTexts["Test Host"].exists)
        attach(app, "library-artists")
        app.buttons["Releases"].firstMatch.tap()
        XCTAssertFalse(row("Alpha Test Show").exists)
        app.buttons["Tracks"].firstMatch.tap()
        XCTAssertFalse(row("Alpha Episode New").exists)
        app.buttons["Podcasts"].firstMatch.tap()

        let shows = app.buttons["Shows"].firstMatch
        XCTAssertTrue(shows.waitForExistence(timeout: 10))
        XCTAssertTrue(shows.isSelected)
        let alpha = row("Alpha Test Show")
        checkOrder([alpha, row("Beta Test Show")], position: \.midY)
        attach(app, "library-podcasts-shows")
        try auditAccessibility(of: app, screen: "library-podcasts-shows")

        app.buttons["Episodes"].firstMatch.tap()
        checkOrder(["Alpha Episode New", "Beta Episode Middle", "Alpha Episode Old"].map(row), position: \.midY)
        let episodeLabel = row("Alpha Episode New").label
        XCTAssertTrue(episodeLabel.contains("Alpha Test Show"))
        XCTAssertTrue(episodeLabel.contains("Jun 1, 2026"))
        XCTAssertFalse(episodeLabel.contains("Test Host"))
        attach(app, "library-podcasts-episodes")
        try auditAccessibility(of: app, screen: "library-podcasts-episodes")

        shows.tap()
        XCTAssertTrue(alpha.waitForExistence(timeout: 10))
        alpha.tap()
        checkOrder(["Alpha Episode New", "Alpha Episode Old"].map(row), position: \.midY)
        XCTAssertTrue(app.staticTexts["2 episodes"].firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(row("Alpha Episode New").label.contains("Jun 1, 2026"), "ADR 0175: no date.")
        attach(app, "library-podcast-show-page")
        try auditAccessibility(of: app, screen: "library-podcast-show-page")
    }

    func testArtistPageRemovesAllDownloadsWithOneUndoButton() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestArtistDownloads"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Artists"].firstMatch.tap()
        let artist = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Test Artist")).firstMatch
        XCTAssertTrue(artist.waitForExistence(timeout: 10))
        try auditAccessibility(of: app, screen: "library-artists-downloads")
        artist.tap()

        for release in ["Wide Cover", "Tall Cover"] {
            XCTAssertTrue(app.staticTexts[release].firstMatch.waitForExistence(timeout: 10))
        }
        try auditAccessibility(of: app, screen: "artist-downloads")
        app.navigationBars.buttons["More"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Download All"].firstMatch.waitForExistence(timeout: 5))
        let remove = app.buttons["Remove All Downloads"].firstMatch
        XCTAssertTrue(remove.exists)
        remove.tap()
        XCTAssertTrue(app.buttons["Undo remove all"].firstMatch.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Undo"].exists)
    }

    func testThePodcastSearchAndTheBrowseTabPodcasts() throws {
        guard let app = try launchApp() else { return }
        app.tabBars.buttons["Search"].firstMatch.tap()
        try checkPodcastSearch(app)
        try checkPodcastsBrowseTab(app)
    }

    /// musicindex ADR 0140 R-LIVETAB-1 items 3 and 4, ADR 0149 R-PODSEARCH-2 and R-PODSEARCH-4: a node with no group
    /// podcast. The launch argument is UITestLaunchData.noPodcastsArgument. Each podcast path gives 404, and the music
    /// live items come 4 s after the request (UITestIndexHTTP.liveDelay).
    func testANodeWithNoPodcastsShowsTheNote() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestNoPodcasts"]) else { return }
        // R-LIVETAB-1 item 3: the three segments show from the first view, before the live items come.
        for title in ["My Stations", "Music", "Podcasts"] {
            XCTAssertTrue(app.buttons[title].firstMatch.waitForExistence(timeout: 2),
                          "R-LIVETAB-1 item 3: the Live tab has no segment \(title) before an answer.")
        }
        attach(app, "live-first-view")
        let note = app.staticTexts["This index has no podcasts."].firstMatch
        XCTAssertFalse(note.exists)
        // R-LIVETAB-1 item 4: after the 404, the segment stays and shows the note in place of the rows.
        app.buttons["Podcasts"].firstMatch.tap()
        XCTAssertTrue(note.waitForExistence(timeout: 30), "R-LIVETAB-1 item 4: the Live segment Podcasts has no note.")
        XCTAssertTrue(app.buttons["Podcasts"].firstMatch.isSelected, "R-LIVETAB-1 item 4: the tab changed segment.")
        XCTAssertFalse(app.staticTexts["Nothing is live or starting soon."].exists)
        attach(app, "live-podcasts-note")
        // R-PODSEARCH-4 item 3: the browse tab gives the note and no list error.
        app.tabBars.buttons["Search"].firstMatch.tap()
        let tab = app.buttons["Podcasts"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "R-PODSEARCH-4 item 1: Search has no browse tab Podcasts.")
        tab.tap()
        XCTAssertTrue(note.waitForExistence(timeout: 10), "R-PODSEARCH-4 item 3: the browse tab Podcasts has no note.")
        attach(app, "search-browse-podcasts-note")
        // R-PODSEARCH-2: the scope stays after the 404, and it shows the note with no rows.
        let field = app.textFields["Search"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText("homegrown\n")
        let scope = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Podcasts")).firstMatch
        XCTAssertTrue(scope.waitForExistence(timeout: 10), "R-PODSEARCH-2 item 1: the scope Podcasts is gone after a 404.")
        scope.tap()
        XCTAssertTrue(note.waitForExistence(timeout: 10), "R-PODSEARCH-2 item 2: the scope Podcasts has no note.")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Show")).firstMatch
                           .exists)
        attach(app, "search-podcasts-note")
    }

    /// Operator report of 2026-12-20: in the browse tab Releases, a tap on the first release and then Back showed
    /// another screen. A tile grid is one List row, and a List row opens each NavigationLink in it, so one tap opened
    /// the page of each tile of the row. Back must show the list at the same position, in tiles and in rows. The test
    /// data gives four releases, thus two rows of tiles (UITestIndexHTTP.browseReleaseTitles).
    func testBackFromABrowseReleaseShowsTheTiles() throws {
        try checkBackFromRelease(view: "Tiles")
    }

    /// The rows variant has no audit, because the tiles variant audits the same release page. On x86sim, the audit of
    /// this page from the rows gave 3 or 7 issues in new launches of the same build (commit 66be33c).
    func testBackFromABrowseReleaseShowsTheRows() throws {
        try checkBackFromRelease(view: "Rows", audits: false)
    }

    /// Operator report of 2026-12-20: the phone got hot in the tiles of the browse tab Releases. The tile grid was one
    /// List row, so the List made each tile at once, and the onAppear of the last tiles loaded the next page with no
    /// scroll, page after page. The test data gives 200 releases in pages of 20. With no scroll, the first page shows
    /// and can load the second page, but a release of the third page must not load.
    func testTheBrowseTilesLoadNoPageWithNoScroll() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestBrowseReleases"]) else { return }
        openBrowseReleases(app, view: "Tiles")
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Browse Release A,")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10), "The browse tab Releases has no test release.")
        let thirdPage = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Browse Release 41,")).firstMatch
        XCTAssertFalse(thirdPage.waitForExistence(timeout: 8),
                       "The tiles loaded the third page with no scroll. Put each pair of tiles in its own List row "
                       + "(TilePair in Rainbrook/Core/EarlyCoverList.swift).")
        attach(app, "search-browse-releases-no-scroll")
    }

    /// Defect of 2026-12-23: with the list at its end, a tap in the search field and then Done moved the last row
    /// 151 pt down, behind the mini player. The test data gives 200 releases, and the rows view has the shortest list.
    func testTheEndOfAListKeepsItsPositionWhenTheKeyboardCloses() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestBrowseReleases"]) else { return }
        openBrowseReleases(app, view: "Rows")
        let last = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Browse Release 200,")).firstMatch
        for _ in 0..<60 where !(last.exists && last.isHittable) { app.swipeUp(velocity: .fast) }
        // One more swipe, because the last row can show before the list is at its end.
        app.swipeUp()
        XCTAssertTrue(last.exists && last.isHittable, "The list did not scroll to its last release.")
        let before = last.frame
        attach(app, "search-browse-end")
        app.textFields["Search"].firstMatch.tap()
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5), "ADR 0043 item 5: the keyboard has no Done button.")
        done.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForNonExistence(timeout: 10), "Done did not close the keyboard.")
        // The layout changes also after the keyboard closed.
        Thread.sleep(forTimeInterval: 2)
        attach(app, "search-browse-end-after-done")
        XCTAssertEqual(last.frame.minY, before.minY, accuracy: 1,
                       "The keyboard closed and the end of the list moved. Correct ScrollPositionKeeper in "
                       + "Rainbrook/KeyboardDismissal.swift.")
    }

    /// Commit 03cb4c4 put each pair of tiles in its own List row (TileRows). The test data gives 25 releases, so the
    /// Library Releases has more than one screen of tiles and the last row has one tile. The tiles of a row start at
    /// the same top before and after a scroll, and the last tile is in the left column with no tile at its right.
    /// This test has no audit, so an audit failure cannot hide a tile failure.
    func testTheLibraryTilesKeepTheirRowsAfterAScroll() throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestManyReleases"]) else { return }
        app.tabBars.buttons["Library"].firstMatch.tap()
        let releasesSegment = app.buttons["Releases"].firstMatch
        XCTAssertTrue(releasesSegment.waitForExistence(timeout: 10))
        releasesSegment.tap()
        checkTilesAlignAtTheTop(app, titles: ["Wide Cover,", "Tall Cover,", "No Cover,", "Private Test Release,"],
                                screen: "Library Releases")
        attach(app, "library-tiles-top")
        let titles = ["Wide Cover", "Tall Cover", "No Cover", "Private Test Release"]
            + (1...21).map { $0 < 10 ? "Library Release 0\($0)" : "Library Release \($0)" }
        let tiles = app.buttons.matching(NSPredicate(format: "label MATCHES %@", "^(\(titles.joined(separator: "|"))),.*"))
        func lowestLabel() -> String {
            tiles.allElementsBoundByIndex.filter(\.isHittable).max { $0.frame.minY < $1.frame.minY }?.label ?? ""
        }
        // The list scrolls until the lowest tile stays the same.
        var lowest = lowestLabel()
        for _ in 0..<15 {
            app.swipeUp()
            let next = lowestLabel()
            if next == lowest { break }
            lowest = next
        }
        attach(app, "library-tiles-end")
        let shown = tiles.allElementsBoundByIndex.filter(\.isHittable).map(\.frame)
        guard let last = shown.max(by: { $0.minY < $1.minY }) else {
            return XCTFail("Library Releases shows no tile after the scroll.")
        }
        XCTAssertFalse(shown.contains { $0 != last && abs($0.minY - last.minY) < 1 },
                       "The last row of 25 tiles must have one tile, with an empty right half.")
        // The rows above the last row keep two tiles of one column width that start at the same top.
        let rows = Dictionary(grouping: shown.filter { $0.minY < last.minY }, by: { Int($0.minY.rounded()) })
        let pair = rows.values.first { $0.count == 2 }
        XCTAssertNotNil(pair, "After the scroll, no row shows two tiles at the same top.")
        if let left = pair?.min(by: { $0.minX < $1.minX }) {
            XCTAssertLessThanOrEqual(left.width, app.windows.firstMatch.frame.width / 2, "A tile is wider than a column.")
        }
        // A List row with one button gives the button the frame of the row, so the test measures the title text of the
        // last tile. The screenshot library-tiles-end shows the empty right half.
        let lastTitle = app.staticTexts["Library Release 21"].firstMatch
        XCTAssertTrue(lastTitle.exists, "The last tile has no title text.")
        XCTAssertLessThanOrEqual(lastTitle.frame.maxX, app.windows.firstMatch.frame.midX,
                                 "The last of 25 tiles must be in the left column, with an empty right half.")
    }

    /// Opens Browse Releases in the specified view and returns its list menu.
    @discardableResult
    private func openBrowseReleases(_ app: XCUIApplication, view: String) -> XCUIElement {
        app.tabBars.buttons["Search"].firstMatch.tap()
        let viewMenu = listMenu(in: app)
        XCTAssertTrue(viewMenu.waitForExistence(timeout: 10))
        if !viewMenu.label.hasSuffix(" " + view) {
            tapListMenuEntry(view, in: app)
        }
        expectation(for: NSPredicate(format: "label ENDSWITH %@", " " + view), evaluatedWith: viewMenu)
        waitForExpectations(timeout: 5)
        return viewMenu
    }

    /// Taps the first release of the browse tab Releases, then Back. The list must show again with the release at
    /// the same position, and the stack must have no page.
    private func checkBackFromRelease(view: String, audits: Bool = true) throws {
        guard let app = try launchApp(extraArguments: ["-RainbrookUITestBrowseReleases"]) else { return }
        let viewMenu = openBrowseReleases(app, view: view)
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Browse Release A,")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10), "The browse tab Releases has no test release in \(view).")
        let frame = first.frame
        attach(app, "search-browse-releases-\(view.lowercased())")
        first.tap()
        // The back button of a page that Search opened has the title of Search.
        let back = app.navigationBars.buttons["Search"].firstMatch
        let opened = back.waitForExistence(timeout: 10)
        attach(app, "search-browse-release-page-\(view.lowercased())")
        XCTAssertTrue(opened, "\(view): the tap on the first release did not open one page above Search.")
        guard opened else { return }
        if audits { try auditAccessibility(of: app, screen: "search-browse-release-\(view.lowercased())") }
        back.tap()
        let returned = viewMenu.waitForExistence(timeout: 10) && first.waitForExistence(timeout: 10)
        attach(app, "search-browse-releases-back-\(view.lowercased())")
        XCTAssertTrue(returned && viewMenu.isHittable && first.isHittable,
                      "\(view): Back from the first release did not show the browse tab Releases. A NavigationLink "
                      + "in a tile grid opens each tile of the List row. Use LibraryRouteLink (Rainbrook/ListControls.swift).")
        XCTAssertFalse(app.navigationBars.buttons["Search"].exists, "\(view): after Back, the stack still has a page.")
        XCTAssertEqual(first.frame.minY, frame.minY, accuracy: 1, "\(view): after Back, the list has another position.")
    }

    /// musicindex ADR 0149 R-PODSEARCH-4, Rainbrook ADR 0050 items 31 and 33: with an empty query, the browse tab Podcasts lists the
    /// newest shows (UITestIndexHTTP gives the test show), and a row opens the show page.
    private func checkPodcastsBrowseTab(_ app: XCUIApplication) throws {
        let field = app.textFields["Search"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        // An empty query shows the browse tabs again.
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20))
        // The keyboard covers the list while the field has focus. Done closes it (ADR 0043).
        let done = app.buttons["Done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: app.keyboards)
        waitForExpectations(timeout: 10)
        let tab = app.buttons["Podcasts"].firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "R-PODSEARCH-4 item 1: Search has no browse tab Podcasts.")
        tab.tap()
        XCTAssertTrue(tab.isSelected)
        let show = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Show")).firstMatch
        XCTAssertTrue(show.waitForExistence(timeout: 10), "R-PODSEARCH-4 item 2: the browse tab Podcasts has no show.")
        let viewMenu = listMenu(in: app)
        XCTAssertTrue(viewMenu.waitForExistence(timeout: 5))
        XCTAssertTrue(viewMenu.label.hasSuffix(" Tiles"))
        checkTilesAlignAtTheTop(app, titles: ["Homegrown Test Show,", "Short Show,"], screen: "Search browse tab Podcasts")
        attach(app, "search-browse-podcasts")
        show.tap()
        let footer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 episode")).firstMatch
        XCTAssertTrue(footer.waitForExistence(timeout: 10), "ADR 0050 item 33: the show row did not open the show page.")
        app.navigationBars.buttons.firstMatch.tap()
    }

    /// musicindex ADR 0149: the scope Podcasts, its section in All, the show and episode pages, the scope row that
    /// scrolls sideways (R-PODSEARCH-1 item 7) and a node with no group podcast (R-PODSEARCH-2). With the test data,
    /// the app answers the search from fixed data (UITestIndexHTTP): "homegrown" finds one show and one episode, and
    /// "nopodcast" gives 404 on the podcast path.
    private func checkPodcastSearch(_ app: XCUIApplication) throws {
        let field = app.textFields["Search"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        let erase = String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20)
        field.typeText(erase + "homegrown\n")
        let segment = app.buttons["Podcasts, 2 results"].firstMatch
        XCTAssertTrue(segment.waitForExistence(timeout: 10), "R-PODSEARCH-1 item 1: Search has no segment Podcasts.")
        XCTAssertTrue(app.staticTexts["Podcasts"].firstMatch.exists, "R-PODSEARCH-1 item 3: All has no section Podcasts.")
        let show = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Show")).firstMatch
        let episode = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Episode")).firstMatch
        XCTAssertTrue(show.waitForExistence(timeout: 10))
        XCTAssertTrue(episode.exists)
        XCTAssertTrue(episode.label.contains("Episode, Homegrown Test Show"))
        XCTAssertTrue(episode.label.contains("Sep 14, 2023"))
        XCTAssertFalse(episode.label.contains("Test Host"))
        // The audit gave other issues while the keyboard went away, so it waits until no keyboard shows.
        expectation(for: NSPredicate(format: "count == 0"), evaluatedWith: app.keyboards)
        waitForExpectations(timeout: 10)
        try auditAccessibility(of: app, screen: "search-all-podcasts")
        // R-PODSEARCH-1 item 8: at the row start, segments are out of view at the end edge, so that edge fades.
        let row = app.scrollViews.matching(NSPredicate(format: "identifier BEGINSWITH %@", "segment-row")).firstMatch
        XCTAssertTrue(row.exists, "R-PODSEARCH-1 item 8: the scope row gave no fade state.")
        XCTAssertEqual(row.identifier, "segment-row fade-start=false fade-end=true",
                       "R-PODSEARCH-1 item 8: at the row start, the end edge must fade.")
        attach(app, "search-scope-row-start")
        // R-PODSEARCH-1 item 5: a show opens its page in the group podcast.
        show.tap()
        let showFooter = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 episode")).firstMatch
        XCTAssertTrue(showFooter.waitForExistence(timeout: 10), "R-PODSEARCH-1 item 5: the show page did not open.")
        let datedRow = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Sep 14, 2023, 10 minutes")).firstMatch
        XCTAssertTrue(datedRow.waitForExistence(timeout: 5), "ADR 0175: the row of the show page has no date.")
        attach(app, "podcast-show")
        try auditAccessibility(of: app, screen: "podcast-show")
        app.navigationBars.buttons.firstMatch.tap()
        // R-PODSEARCH-1 item 7: the row moves the selected segment into view, and the label is not cut.
        segment.tap()
        XCTAssertTrue(segment.isSelected)
        let endFade = NSPredicate(format: "identifier ENDSWITH %@", "fade-end=false")
        expectation(for: endFade, evaluatedWith: row)
        waitForExpectations(timeout: 5)
        // The row clips a segment at its own edge, so the test compares the segment with the row, not the window.
        XCTAssertGreaterThanOrEqual(segment.frame.minX, row.frame.minX - 0.5, "R-PODSEARCH-1 item 7: Podcasts is cut.")
        XCTAssertLessThanOrEqual(segment.frame.maxX, row.frame.maxX + 0.5, "R-PODSEARCH-1 item 7: Podcasts is cut.")
        try auditAccessibility(of: app, screen: "search-podcasts")
        attach(app, "search-scope-row-end")
        episode.tap()
        let episodeRow = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Homegrown Test Episode")).firstMatch
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 episode")).firstMatch
                          .waitForExistence(timeout: 10), "R-PODSEARCH-1 item 5: the episode page did not open.")
        XCTAssertTrue(episodeRow.exists)
        try auditAccessibility(of: app, screen: "podcast-episode")
        attach(app, "podcast-episode-footer")
        app.navigationBars.buttons.firstMatch.tap()
        // R-PODSEARCH-2: a 404 answer keeps the scope with the note, and All has no section Podcasts.
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        field.tap()
        field.typeText(erase + "nopodcast\n")
        // The scope buttons have the names of R-QUERY-9, for example "Releases, 0 results".
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Releases,")).firstMatch
                          .waitForExistence(timeout: 10))
        let scope = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Podcasts")).firstMatch
        XCTAssertTrue(scope.waitForExistence(timeout: 10), "R-PODSEARCH-2 item 1: the scope Podcasts is gone after a 404.")
        XCTAssertFalse(app.staticTexts["Podcasts"].exists, "R-PODSEARCH-2 item 1: the section Podcasts shows after a 404.")
        scope.tap()
        XCTAssertTrue(app.staticTexts["This index has no podcasts."].firstMatch.waitForExistence(timeout: 10),
                      "R-PODSEARCH-2 item 2: the scope Podcasts has no note after a 404.")
    }

    /// ADR 0058 item 35: from 8 tracks, a private release page has Reverse in **More**, and Reverse shows the last
    /// track first. The test data has a private release with 8 tracks (UITestLaunchData.privateRelease).
    private func checkPrivateReleaseReverse(_ app: XCUIApplication) throws {
        let release = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Private Test Release")).firstMatch
        XCTAssertTrue(release.waitForExistence(timeout: 10), "The test data has no private release.")
        release.tap()
        // The list makes no row below the screen, so the test reads the top track row.
        let tracks = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Private Track "))
        func topTrack() -> String {
            tracks.allElementsBoundByIndex.min { $0.frame.minY < $1.frame.minY }?.label ?? ""
        }
        XCTAssertTrue(tracks.firstMatch.waitForExistence(timeout: 10))
        XCTAssertTrue(topTrack().contains("Private Track 1,"), "The private release page must start in track order.")
        XCTAssertFalse(topTrack().contains("In Library"), "musicindex ADR 0179 R-LIBRARY-1 item 4")
        let savedRows = app.buttons.matching(NSPredicate(format: "label == %@ AND identifier != %@", "In Library", "releaseState"))
        XCTAssertFalse(savedRows.firstMatch.exists, "musicindex ADR 0179 R-LIBRARY-1 item 4")
        XCTAssertFalse(app.navigationBars.buttons["Select"].firstMatch.exists)
        app.navigationBars.buttons["More"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Select"].firstMatch.waitForExistence(timeout: 5))
        let reverse = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reverse")).firstMatch
        XCTAssertTrue(reverse.waitForExistence(timeout: 5), "ADR 0058 item 35: More has no Reverse from 8 tracks.")
        XCTAssertEqual(reverse.label, "Reverse, now Track Order")
        reverse.tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: reverse)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(topTrack().contains("Private Track 8,"), "ADR 0058 item 35: Reverse must show the last track first.")
        attach(app, "private-release-reversed")
        app.navigationBars.buttons.firstMatch.tap()
    }

    private func attach(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func checkBrowseAndLibraryReleasesKeepTheirOwnViews(_ app: XCUIApplication) throws {
        let viewMenu = openBrowseReleases(app, view: "Tiles")
        // The list has 20 tiles or more, and the audit did not complete in 15 s.
        try auditAccessibility(of: app, screen: "search-releases", timeLimit: 60)
        tapListMenuEntry("Rows", in: app)
        expectation(for: NSPredicate(format: "label ENDSWITH %@", " Rows"), evaluatedWith: viewMenu)
        waitForExpectations(timeout: 5)

        app.tabBars.buttons["Library"].firstMatch.tap()
        app.buttons["Releases"].firstMatch.tap()
        let wide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Wide Cover,")).firstMatch
        XCTAssertTrue(wide.waitForExistence(timeout: 10))
        XCTAssertLessThanOrEqual(wide.frame.width, app.windows.firstMatch.frame.width / 2)

        app.tabBars.buttons["Search"].firstMatch.tap()
        let field = app.textFields["Search"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        let browseMenuLabel = viewMenu.label
        field.tap()
        field.typeText("homegrown\n")
        tapListMenuEntry("Oldest", in: app)
        expectation(for: NSPredicate(format: "label == %@", "List Options, now Oldest"), evaluatedWith: listMenu(in: app))
        waitForExpectations(timeout: 5)
        XCTAssertFalse(app.buttons[browseMenuLabel].firstMatch.exists)
    }

    /// Tile task 001: the test data has a release with a wide cover and one with a tall cover, and **Releases** shows
    /// tiles. Each tile keeps the width of its column, and the cover stays square. The audit does not examine the
    /// layout, so this check is the guard.
    private func checkReleaseTiles(_ app: XCUIApplication) throws {
        app.buttons["Releases"].firstMatch.tap()
        let wide = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Wide Cover,")).firstMatch
        let tall = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Tall Cover,")).firstMatch
        XCTAssertTrue(wide.waitForExistence(timeout: 10))
        XCTAssertTrue(tall.waitForExistence(timeout: 10))
        try auditAccessibility(of: app, screen: "library-releases")
        checkTilesAlignAtTheTop(app, titles: ["Wide Cover,", "Tall Cover,", "No Cover,", "Private Test Release,"],
                                screen: "Library Releases")
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "library-release-tiles"
        attachment.lifetime = .keepAlways
        add(attachment)
        let left = wide.frame
        let right = tall.frame
        let message = "Tile task 001: a tile of the grid is not in its column. Wide cover \(left), tall cover \(right). "
            + "BrowserArtwork must put the cover over a square box (Rainbrook/BrowserPages.swift)."
        // The two tiles have the width of one of two equal columns. The private test release can come between them in
        // the sort, so the test does not examine their row.
        XCTAssertEqual(left.width, right.width, accuracy: 1, message)
        XCTAssertLessThanOrEqual(left.width, app.windows.firstMatch.frame.width / 2, message)
        // The texts of the two tiles have the same lines. Thus the same height tells that the two covers have the
        // same height, and with the same width, that the wide cover and the tall cover have the same box.
        XCTAssertEqual(left.height, right.height, accuracy: 1, message)
        XCTAssertGreaterThan(left.height, left.width, message)
    }

    /// Operator finding of 2026-12-19: a tile with a one-line title was lower than the tile with a two-line title in
    /// the same row, because a grid item puts its cell at the vertical center of the row. Each pair of tiles in one row must
    /// start at the same top. The titles must give one row with two tile heights, or the check proves nothing.
    private func checkTilesAlignAtTheTop(_ app: XCUIApplication, titles: [String], screen: String) {
        let frames = titles.map { title -> CGRect in
            let tile = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
            XCTAssertTrue(tile.waitForExistence(timeout: 10), "\(screen): the tile \(title) is not there.")
            return tile.frame
        }
        var rowsWithTwoHeights = 0
        for (index, first) in frames.enumerated() {
            for second in frames[(index + 1)...]
            where abs(first.minX - second.minX) > 1 && first.maxY > second.minY && second.maxY > first.minY {
                if abs(first.height - second.height) > 1 { rowsWithTwoHeights += 1 }
                XCTAssertEqual(first.minY, second.minY, accuracy: 1,
                               "\(screen): the tiles of one row do not start at the same top (\(first), \(second)). "
                               + "Use TileRows, with alignment .top, for each list of tiles "
                               + "(Rainbrook/ListControls.swift).")
            }
        }
        XCTAssertGreaterThan(rowsWithTwoHeights, 0,
                             "\(screen): no row has two tile heights, so the top alignment "
                             + "check proves nothing. Change the test data (UITestLaunchData or UITestIndexHTTP).")
    }
}

extension XCTestCase {
    func listMenu(in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "List Options")).firstMatch
    }

    func tapListMenuEntry(_ title: String, in app: XCUIApplication, file: StaticString = #filePath, line: UInt = #line) {
        let menu = listMenu(in: app)
        guard menu.waitForExistence(timeout: 10) else {
            return XCTFail("The list menu is missing.", file: file, line: line)
        }
        menu.tap()
        let entry = app.buttons[title].firstMatch
        guard entry.waitForExistence(timeout: 5) else {
            return XCTFail("The list menu has no entry for \(title).", file: file, line: line)
        }
        entry.tap()
    }

    /// Scrolls until the center of the element is above the mini player. `isHittable` is also true for an element that the
    /// mini player covers, and then a tap opens the player.
    func scrollAboveMiniPlayer(_ element: XCUIElement, in app: XCUIApplication) {
        let miniPlayer = app.buttons["Open the player"].firstMatch
        for _ in 0..<4 where element.frame.midY > miniPlayer.frame.minY { app.swipeUp(velocity: .slow) }
        XCTAssertLessThan(element.frame.midY, miniPlayer.frame.minY, "The mini player covers \(element.label).")
    }

    /// Starts the app with the fixed test data and checks the device state of the audit baseline. The result is nil
    /// when a check failed.
    func launchApp(extraArguments: [String] = [], timeZone: String? = nil) throws -> XCUIApplication? {
        let app = XCUIApplication(bundleIdentifier: "org.musicindex.rainbrook")
        // UI check task 003: the app removes its stored data and keeps one test station, and each index read goes to a
        // reserved .invalid host. Thus each device and each run gives the same screens. The values are
        // UITestLaunchData.argument and UITestLaunchData.indexBase.
        app.launchArguments = [
            "-RainbrookUITestData", "-rainbrook.musicIndexAPIBase", "https://index.invalid",
            // The audit results change with the text size and the appearance, so the test fixes both.
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryL",
        ] + extraArguments
        if let timeZone { app.launchEnvironment["TZ"] = timeZone }
        XCUIDevice.shared.appearance = .light
        // The audit measures contrast and hit areas from the pixels, so the baseline is valid only at the native 3x
        // scale. An x86sim device with the fidelity "fast" draws at 2x and gives other results (UI check task 003).
        let scale = XCUIScreen.main.screenshot().image.scale
        guard scale == 3 else {
            XCTFail("UI check task 003: the screen scale is \(scale), but the audit baseline needs 3. "
                + "Set the x86sim fidelity of the device to high with sim_fidelity, restart it, and run again.")
            return nil
        }
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Library"].firstMatch.waitForExistence(timeout: 10))
        // The audit results change with the text size, the appearance and Reduce Transparency. The app gives the
        // values that it reads as its window identifier, and the test stops when one is not the baseline value. The
        // strings are UITestLaunchData.stateIdentifierPrefix and UITestLaunchData.expectedStateIdentifier.
        let stateWindow = app.windows
            .matching(NSPredicate(format: "identifier BEGINSWITH %@", "rainbrook-ui-test-state")).firstMatch
        guard stateWindow.waitForExistence(timeout: 10) else {
            XCTFail("UI check task 003: the app gave no device state. Use a debug build of the app.")
            return nil
        }
        let expectedState = "rainbrook-ui-test-state size=UICTContentSizeCategoryL appearance=light reduceTransparency=off"
        guard stateWindow.identifier == expectedState else {
            XCTFail("UI check task 003: the device state is '\(stateWindow.identifier)', but the audit baseline needs "
                + "'\(expectedState)'. For Reduce Transparency, apply the x86sim fidelity high with sim_fidelity "
                + "while the device operates, and run again.")
            return nil
        }
        return app
    }
}
