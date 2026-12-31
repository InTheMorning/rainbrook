import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class SearchBrowseTests: XCTestCase {
    func testTabsAndSelection() {
        var model = SearchBrowse()
        XCTAssertEqual(model.tabs.map(\.title), ["Releases", "Artists", "Podcasts", "Backstage"])
        XCTAssertEqual(model.tab, .releases)
        model.tab = .artists
        XCTAssertEqual(model.tab, .artists)
    }

    func testReleaseQueriesKeepTheSelectedKind() {
        XCTAssertEqual(SearchBrowse().releaseFilter, .all)
        for kind in [ReleaseFilter.all, .albumsAndEps, .singles] {
            XCTAssertEqual(SearchBrowse.releasesQuery(for: kind).releases, kind)
        }
        XCTAssertNil(SearchBrowse.podcastsQuery.releases)
    }

    func testArtistSectionKeepsTheFollow() {
        let name = BrowserRoute.artistName(key: "artist", name: "Artist")
        let nameSingles = BrowserRoute.artistName(key: "artist", name: "Artist", section: .singles)
        XCTAssertEqual(nameSingles.follow, name.follow)
        let publisher = BrowserRoute.artistPublisher(feedGuid: "feed", name: "Artist")
        let publisherSingles = BrowserRoute.artistPublisher(feedGuid: "feed", name: "Artist", section: .singles)
        XCTAssertEqual(publisherSingles.follow, publisher.follow)
    }

    func testSpanDayUsesTheLocalDayAtUnixZero() {
        let day = PageHeaderText.spanDay(unixSecs: 0, locale: Locale(identifier: "en_US"),
                                         timeZone: TimeZone(secondsFromGMT: -18_000)!)
        XCTAssertEqual(day.year, 1969)
        XCTAssertEqual(day.month, 12)
        XCTAssertEqual(day.day, 31)
        XCTAssertEqual(day.monthDayText, "Dec 31")
        XCTAssertEqual(day.dateText, "Dec 31, 1969")
    }

    /// ADR 0050 item 17 and musicindex ADR 0158 R-AGREED-3 item 7: the crate gives the sequence of the tabs.
    func testTracksTabFollowsTheCapability() {
        var model = SearchBrowse()
        model.recentTracks = true
        XCTAssertEqual(model.tabs.map(\.title), ["Releases", "Artists", "Tracks", "Podcasts", "Backstage"])
        XCTAssertEqual(model.tab, .releases)
        model.tab = .artists
        model.recentTracks = false
        XCTAssertEqual(model.tab, .artists)
        model.recentTracks = true
        model.tab = .tracks
        model.recentTracks = true
        XCTAssertEqual(model.tab, .tracks)
        model.recentTracks = false
        XCTAssertEqual(model.tab, .releases)
        XCTAssertEqual(model.tabs, [.releases, .artists, .podcasts, .backstage])
        model.tab = .podcasts
        model.recentTracks = true
        model.recentTracks = false
        XCTAssertEqual(model.tab, .podcasts, "The Podcasts tab does not need the capability of Tracks.")
    }

    func testSortMenu() {
        let sorts: [ListSort] = [.aToZ, .newest]
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: sorts).map(\.title), ["A to Z", "Newest"])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .backstage, sorts: sorts), sorts)
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .releases, sorts: sorts), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .tracks, sorts: sorts), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: [.aToZ]), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: []), [])
    }

    private func row(_ id: String, heading: String?) -> ArtistBrowseRow {
        ArtistBrowseRow(isExplicit: false, id: id, name: id, imageUrl: nil, dot: .artist, hollow: false, linkState: .name,
                        subtitle: "Artist", heading: heading, target: .artistName(artistKey: id, name: id))
    }

    func testRailSpeaksTheFirstLetterAsWords() {
        XCTAssertEqual(LetterRail.spoken("#"), "Number or symbol")
        XCTAssertEqual(LetterRail.spoken("Q"), "Q")
    }

    func testRailMarksTheChosenLetterUntilTheJumpArrives() {
        var rail = LetterRail()
        rail.show("#")
        rail.choose("X")
        XCTAssertEqual(rail.marked, "X", "The visible rows are those of the list before the jump")
        rail.arrived("Y")
        XCTAssertEqual(rail.marked, "Y")
        rail.show("Z")
        XCTAssertEqual(rail.marked, "Z")
    }

    func testRailMarksTheVisibleRowsAfterAChoiceThatStartedNoJump() {
        var rail = LetterRail()
        rail.show("A")
        rail.choose("X")
        rail.cancelChoice()
        XCTAssertEqual(rail.marked, "A")
        XCTAssertEqual(rail.value, "A")
        rail.show("B")
        XCTAssertEqual(rail.marked, "B")
    }

    func testRailKeepsMissingLetterUntilScrollAfterArrival() {
        var rail = LetterRail()
        XCTAssertEqual(rail.value, "#")
        rail.show("R")
        XCTAssertEqual(rail.value, "R")
        rail.choose("Q")
        rail.show("P")
        XCTAssertEqual(rail.value, "Q")
        rail.arrived("R")
        rail.show("R")
        XCTAssertEqual(rail.value, "Q")
        rail.choose(railLetterStep(letter: rail.value, offset: -1, reverse: false))
        XCTAssertEqual(rail.value, "P")
        rail.show("R")
        XCTAssertEqual(rail.value, "P")
        rail.arrived("R")
        rail.show("S")
        XCTAssertNil(rail.chosen)
        XCTAssertEqual(rail.value, "S")
        rail.choose("Z")
        rail.arrived(nil)
        rail.show(nil)
        XCTAssertEqual(rail.value, "Z")
        rail.show("A")
        XCTAssertEqual(rail.value, "A")
    }

    func testArtistNameTargetAndCover() {
        var artist = row("artist-key", heading: "A")
        XCTAssertEqual(artist.target.route, .artistName(key: "artist-key", name: "artist-key"))
        XCTAssertNil(Cover(artist.imageUrl, source: .index))
        artist.imageUrl = "https://example.com/cover.jpg"
        XCTAssertEqual(Cover(artist.imageUrl, source: .index)?.address, artist.imageUrl)
    }

    func testARowThatAppearsWhileTheListSettlesStartsNoLoadOfEarlierRows() {
        var edge = EarlierRowsEdge()
        edge.setRows((0..<200).map { "h\($0)" } + ["k0"])
        edge.startSettling()
        XCTAssertFalse(edge.appeared("h0"))
        XCTAssertFalse(edge.appeared("k0"))
        edge.disappeared("h0")
        XCTAssertFalse(edge.settled(), "The list shows no row near its start")
        XCTAssertFalse(edge.appeared("h20"))
        XCTAssertTrue(edge.appeared("h19"), "The person scrolled to the start")
    }

    /// The screen keeps each browse list, so the rows of a list that does not show can appear.
    func testARowOfAListThatDoesNotShowStartsNoLoad() {
        var demand = ArtistRowDemand()
        demand.setRows((0..<60).map { "r\($0)" })
        XCTAssertEqual(demand.appeared("r59", isShown: false), ArtistRowDemand.Loads())
        XCTAssertEqual(demand.appeared("r0", isShown: false), ArtistRowDemand.Loads())
        XCTAssertEqual(demand.shownAgain(), ArtistRowDemand.Loads(later: true, earlier: true),
                       "The rows on the screen ask again when the list shows.")
        demand.disappeared("r0")
        XCTAssertEqual(demand.shownAgain(), ArtistRowDemand.Loads(later: true))
        demand.disappeared("r59")
        XCTAssertEqual(demand.shownAgain(), ArtistRowDemand.Loads())
    }

    func testARowNearAnEdgeOfAShownListStartsItsLoad() {
        var demand = ArtistRowDemand()
        demand.setRows((0..<60).map { "r\($0)" })
        XCTAssertEqual(demand.appeared("r30", isShown: true), ArtistRowDemand.Loads())
        XCTAssertEqual(demand.appeared("r40", isShown: true), ArtistRowDemand.Loads(later: true))
        XCTAssertEqual(demand.appeared("r19", isShown: true), ArtistRowDemand.Loads(earlier: true))
        demand.earlierRows.startSettling()
        XCTAssertEqual(demand.shownAgain(), ArtistRowDemand.Loads(later: true),
                       "While the list settles, a row near the start starts no load.")
    }

    /// The scope row is complete before the node options arrive, as in Rainbrook for Android.
    func testTheFirstSearchViewHasEachScope() {
        let view = SearchListView.first(baseUrl: "https://search.example")
        XCTAssertEqual(view.scopes.map(\.scope), [.releases, .tracks, .artists, .backstage, .podcasts])
        XCTAssertTrue(view.scopes.allSatisfy { $0.rows.isEmpty && $0.state == .idle })
    }

    func testAVisibleStartLoadsEarlierRowsAfterTheListSettles() {
        var edge = EarlierRowsEdge()
        edge.setRows(["k0", "k1"])
        edge.startSettling()
        XCTAssertFalse(edge.appeared("k0"))
        XCTAssertTrue(edge.settled())
    }

    /// ADR 0050 item 9, the operator choice of 2026-12-18: the **Releases** and **Podcasts** browse tabs have a view,
    /// and it is the view of the Library **Releases**. **Artists**, **Tracks** and the search results stay rows.
    func testReleasesAndPodcastsBrowseTabsHaveTheViewOfLibraryReleases() {
        XCTAssertEqual(SearchBrowse.viewList(tab: .releases, hasQuery: false), .releases)
        XCTAssertEqual(SearchBrowse.viewList(tab: .podcasts, hasQuery: false), .releases)
        XCTAssertNil(SearchBrowse.viewList(tab: .artists, hasQuery: false))
        XCTAssertNil(SearchBrowse.viewList(tab: .tracks, hasQuery: false))
        XCTAssertNil(SearchBrowse.viewList(tab: .backstage, hasQuery: false))
        for tab in browseTabs() {
            XCTAssertNil(SearchBrowse.viewList(tab: tab, hasQuery: true), "\(tab) with a query")
        }
    }
}
