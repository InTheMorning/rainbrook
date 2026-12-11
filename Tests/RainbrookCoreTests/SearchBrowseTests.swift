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

    func testSortMenu() {
        let sorts: [ArtistBrowseSort] = [.aToZ, .newest]
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: sorts).map(\.title), ["A to Z", "Newest"])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .releases, sorts: sorts), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .tracks, sorts: sorts), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: [.aToZ]), [])
        XCTAssertEqual(SearchBrowse.sortMenu(tab: .artists, sorts: []), [])
    }

    private func row(_ id: String, heading: String?) -> ArtistBrowseRow {
        ArtistBrowseRow(id: id, name: id, imageUrl: nil, dot: .artist, hollow: false,
                        subtitle: "Artist", heading: heading, target: .artistName(artistKey: id, name: id))
    }

    func testRailSpeaksTheFirstLetterAsWords() {
        XCTAssertEqual(LetterRail.spoken("#"), "Number or symbol")
        XCTAssertEqual(LetterRail.spoken("Q"), "Q")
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
        rail.choose(railLetterStep(letter: rail.value, offset: -1))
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
