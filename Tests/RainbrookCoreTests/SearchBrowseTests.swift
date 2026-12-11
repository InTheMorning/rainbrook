import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class SearchBrowseTests: XCTestCase {
    func testTabsAndSelection() {
        var model = SearchBrowse()
        XCTAssertEqual(model.tabs.map(\.title), ["Releases", "Artists"])
        XCTAssertEqual(model.tab, .releases)
        model.tab = .artists
        XCTAssertEqual(model.tab, .artists)
    }

    /// ADR 0050 items 1 and 17.
    func testTracksTabFollowsTheCapability() {
        var model = SearchBrowse()
        model.recentTracks = true
        XCTAssertEqual(model.tabs.map(\.title), ["Releases", "Artists", "Tracks"])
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
        XCTAssertEqual(model.tabs, [.releases, .artists])
    }

    func testSortMenuAndRail() {
        let sorts: [ArtistBrowseSort] = [.aToZ, .newest]
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: sorts).map(\.title), ["A to Z", "Newest"])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .releases, sorts: sorts), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .tracks, sorts: sorts), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: [.aToZ]), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: []), [])
        for tab in BrowseTab.allCases {
            for sort in sorts {
                XCTAssertEqual(SearchBrowse.showsRail(tab: tab, sort: sort), tab == .artists && sort == .aToZ)
            }
        }
    }

    private func row(_ id: String, heading: String?) -> ArtistBrowseRow {
        ArtistBrowseRow(id: id, name: id, imageUrl: nil, dot: .artist, hollow: false,
                        subtitle: "Artist", heading: heading, target: .artistName(artistKey: id, name: id))
    }

    private func view(_ rows: [ArtistBrowseRow]) -> ArtistBrowseView {
        ArtistBrowseView(filter: .off, sort: .aToZ, sorts: [.aToZ], rows: rows, state: .idle,
                         hasMore: false, canLoadMore: false, earlierState: .idle,
                         hasEarlier: false, canLoadEarlier: false, jump: nil)
    }

    func testSectionsKeepSequenceAndStableIDsAfterEarlierRows() {
        let rows = [row("a2", heading: "A"), row("a3", heading: "A"), row("b", heading: "B")]
        let sections = view(rows).sections
        XCTAssertEqual(sections.map(\.id), ["A", "B"])
        XCTAssertEqual(sections.map(\.heading), ["A", "B"])
        XCTAssertEqual(sections.map { $0.rows.map(\.id) }, [["a2", "a3"], ["b"]])
        let earlier = view([row("hash", heading: "#"), row("a1", heading: "A")] + rows).sections
        XCTAssertEqual(earlier.map(\.id), ["#", "A", "B"])
        XCTAssertEqual(Array(earlier.suffix(2)).map(\.id), sections.map(\.id))
        let newest = view([row("b", heading: nil), row("a", heading: nil)]).sections
        XCTAssertEqual(newest.count, 1)
        XCTAssertEqual(newest.first?.id, "")
        XCTAssertNil(newest.first?.heading)
        XCTAssertEqual(newest.first?.rows.map(\.id), ["b", "a"])
        XCTAssertTrue(view([]).sections.isEmpty)
    }

    func testRailLettersAndEqualSpacing() {
        let letters = LetterRail.letters
        XCTAssertEqual(letters.count, 27)
        for count in [27, 40] { XCTAssertEqual(LetterRail.shown(limit: count), letters) }
        for limit in 2...26 {
            let shown = LetterRail.shown(limit: limit)
            XCTAssertEqual(shown.count, limit)
            XCTAssertEqual(Set(shown).count, limit)
            XCTAssertEqual(shown.first, "#")
            XCTAssertEqual(shown.last, "Z")
            let indexes = shown.map { letters.firstIndex(of: $0)! }
            let gaps = zip(indexes.dropFirst(), indexes).map(-)
            XCTAssertLessThanOrEqual(gaps.max()! - gaps.min()!, 1)
        }
        for limit in [2, 13, 27] {
            let shown = LetterRail.shown(limit: limit)
            for letter in shown { XCTAssertEqual(LetterRail.marked(letter, in: shown), letter) }
            for letter in letters { XCTAssertNotNil(LetterRail.marked(letter, in: shown)) }
        }
        XCTAssertEqual(LetterRail.marked("J", in: ["#", "I", "K", "Z"]), "I")
        XCTAssertNil(LetterRail.marked(nil, in: letters))
        XCTAssertEqual(LetterRail.shown(limit: -1), ["#", "Z"])
        XCTAssertEqual(LetterRail.shown(limit: 1), ["#", "Z"])
        for (index, letter) in letters.enumerated() {
            XCTAssertEqual(LetterRail.letter(at: (Double(index) + 0.5) / 27), letter)
        }
        XCTAssertEqual(LetterRail.letter(at: -1), "#")
        XCTAssertEqual(LetterRail.letter(at: 2), "Z")
        XCTAssertEqual(LetterRail.spoken("#"), "Number or symbol")
        XCTAssertEqual(LetterRail.spoken("Q"), "Q")
    }

    func testRailStepsStopAtEnds() {
        XCTAssertEqual(LetterRail.step(from: "#", by: 1), "A")
        XCTAssertEqual(LetterRail.step(from: "Z", by: 1), "Z")
        XCTAssertEqual(LetterRail.step(from: "#", by: -1), "#")
        XCTAssertEqual(LetterRail.step(from: "R", by: -1), "Q")
        XCTAssertEqual(LetterRail.step(from: "R", by: Int.max), "Z")
        XCTAssertEqual(LetterRail.step(from: "R", by: Int.min), "#")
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
        rail.choose(LetterRail.step(from: rail.value, by: -1))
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

    func testArtistNameTargetAndImageURL() {
        var artist = row("artist-key", heading: "A")
        XCTAssertEqual(artist.target.route, .artistName(key: "artist-key", name: "artist-key"))
        XCTAssertNil(artist.imageURL)
        artist.imageUrl = "https://example.com/cover.jpg"
        XCTAssertEqual(artist.imageURL?.absoluteString, artist.imageUrl)
    }
}
