import Foundation
import XCTest
@testable import RainbrookCore

final class LibrarySearchTests: XCTestCase {
    private func track(_ id: String, title: String, artist: String = "Artist", release: String = "Other") -> LibraryTrack {
        LibraryTrack(feedGuid: "feed-\(id)", trackGuid: id, title: title, artist: artist,
                     releaseTitle: release, typeWord: "Track", audioURL: URL(string: "https://example.com/audio.mp3")!)
    }

    private func release(_ id: String, title: String, artist: String = "Artist", tracks: [LibraryTrack] = []) -> LibraryRelease {
        LibraryRelease(feedGuid: id, title: title, artist: artist, typeWord: "Album", tracks: tracks)
    }

    func testReleaseTitleMatchHasNoTrackDetailEvenWhenTrackMatches() {
        let release = release("r", title: "Rain", tracks: [track("t", title: "Rain song")])
        XCTAssertEqual(librarySearch(LibraryContents(releases: [release]), text: "rain"),
                       [.release(release, matchedTrack: nil)])
    }

    func testTrackMatchGivesOnlyReleaseWithFirstMatchedTrackInReleaseOrder() {
        let release = release("r", title: "Album", tracks: [
            track("skip", title: "Sun"), track("z", title: "Rain two"), track("a", title: "Rain one")
        ])
        XCTAssertEqual(librarySearch(LibraryContents(releases: [release]), text: "rain"),
                       [.release(release, matchedTrack: "Rain two")])
    }

    func testSingleTracksFollowReleasesInLibraryOrder() {
        let releases = [release("z", title: "Rain Z"), release("a", title: "Rain A")]
        let tracks = [track("z", title: "Rain Z"), track("a", title: "Rain A")]
        let rows = librarySearch(LibraryContents(releases: releases, singleTracks: tracks), text: "rain")
        XCTAssertEqual(rows, [.release(releases[0], matchedTrack: nil), .release(releases[1], matchedTrack: nil),
                              .track(tracks[0]), .track(tracks[1])])
        XCTAssertEqual(Set(rows.map(\.id)).count, 4)
    }

    func testDefaultLimitIsFiveAndReleasesComeFirst() {
        let releases = (0..<6).map { release("\($0)", title: "Rain \($0)") }
        let tracks = [track("single", title: "Rain")]
        let contents = LibraryContents(releases: releases, singleTracks: tracks)
        XCTAssertEqual(librarySearch(contents, text: "rain"), releases.prefix(5).map { .release($0, matchedTrack: nil) })
        let fewer = LibraryContents(releases: Array(releases.prefix(4)), singleTracks: tracks + [track("last", title: "Rain")])
        XCTAssertEqual(librarySearch(fewer, text: "rain").last, .track(tracks[0]))
        XCTAssertEqual(librarySearch(fewer, text: "rain").count, 5)
        XCTAssertEqual(librarySearch(contents, text: "rain", limit: 1), [.release(releases[0], matchedTrack: nil)])
        XCTAssertTrue(librarySearch(contents, text: "rain", limit: 0).isEmpty)
        XCTAssertTrue(librarySearch(contents, text: "rain", limit: -1).isEmpty)
    }

    func testTitleFieldReadsOnlyTitle() {
        let release = release("r", title: "Album", artist: "Rain", tracks: [track("t", title: "Rain song")])
        let single = track("single", title: "Sun", artist: "Rain", release: "Rain")
        XCTAssertEqual(librarySearch(LibraryContents(releases: [release], singleTracks: [single]), text: "title:rain"),
                       [.release(release, matchedTrack: "Rain song")])
    }

    func testArtistFieldReadsOnlyArtist() {
        let release = release("r", title: "Rain", artist: "Sun", tracks: [track("t", title: "Sun", artist: "Rain")])
        let single = track("single", title: "Rain", artist: "Sun", release: "Rain")
        XCTAssertEqual(librarySearch(LibraryContents(releases: [release], singleTracks: [single]), text: "artist:rain"),
                       [.release(release, matchedTrack: "Sun")])
    }

    func testReleaseFieldUsesParentReleaseTitleAndSingleTrackReleaseTitle() {
        let release = release("r", title: "Rain", tracks: [track("t", title: "Sun", release: "Old title")])
        let single = track("single", title: "Sun", release: "Rain")
        let other = track("other", title: "Rain")
        XCTAssertEqual(librarySearch(LibraryContents(releases: [release], singleTracks: [single, other]), text: "release:rain"),
                       [.release(release, matchedTrack: nil), .track(single)])
        XCTAssertEqual(librarySearch(LibraryContents(releases: [release]), text: "title:sun release:rain"),
                       [.release(release, matchedTrack: "Sun")])
    }

    func testExclusionRemovesMatchingRowsAndSelectsFirstRemainingTrack() {
        let release = release("r", title: "Album", tracks: [track("a", title: "Rain live"), track("b", title: "Rain studio")])
        let single = track("single", title: "Rain live")
        XCTAssertEqual(librarySearch(LibraryContents(releases: [release], singleTracks: [single]), text: "rain -live"),
                       [.release(release, matchedTrack: "Rain studio")])
    }

    func testWordsPhrasesCaseAndDiacriticsUseRustMatch() {
        let release = release("r", title: "Été blue moon", artist: "Béa")
        let contents = LibraryContents(releases: [release])
        XCTAssertEqual(librarySearch(contents, text: "ETE \"blue moon\" BEA"), [.release(release, matchedTrack: nil)])
        XCTAssertTrue(librarySearch(contents, text: "ete missing").isEmpty)
        XCTAssertTrue(librarySearch(contents, text: "\"moon blue\"").isEmpty)
    }

    func testOtherFieldsDoNotFilterLibraryMatches() {
        let release = release("r", title: "Rain")
        XCTAssertEqual(librarySearch(LibraryContents(releases: [release]), text: "rain kind:track"),
                       [.release(release, matchedTrack: nil)])
    }

    func testNoMatchAndEmptyQueryGiveNoRows() {
        let contents = LibraryContents(releases: [release("r", title: "Rain")], singleTracks: [track("t", title: "Sun")])
        for query in ["missing", "", "  \n "] {
            XCTAssertTrue(librarySearch(contents, text: query).isEmpty)
        }
        XCTAssertTrue(librarySearch(LibraryContents(), text: "rain").isEmpty)
    }

    func testMessageKeepsNewSixthTrackOutUntilDismissed() {
        let tracks = (0..<6).map { track("\($0)", title: "Rain \($0)") }
        let before = librarySearch(LibraryContents(singleTracks: tracks), text: "rain")
        let after = librarySearch(LibraryContents(singleTracks: tracks.filter { $0.id != tracks[4].id }), text: "rain")
        XCTAssertEqual(librarySearchVisibleRows(after, before: before, hasMessage: true), Array(before.prefix(4)))
        XCTAssertEqual(librarySearchVisibleRows(after, before: before, hasMessage: false), after)
    }
}
