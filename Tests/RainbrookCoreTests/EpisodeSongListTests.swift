import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The case files of `musicindex-api` test the rules of the list. These tests examine the text and the values that the
/// app adds to a row.
final class EpisodeSongListTests: XCTestCase {
    private func row(artist: String? = "Band", isTitleUnknown: Bool = false) -> EpisodeSongList.Row {
        .init(EpisodeSongRow(split: 1, start: 65.5, title: "Title", isTitleUnknown: isTitleUnknown, artist: artist,
                             imageUrl: "https://node.example/a.jpg", state: .unknown), language: "en")
    }

    func testARowHasTheValuesOfTheCrateAndTheTimeTexts() {
        XCTAssertEqual(row().split, 1)
        XCTAssertEqual(row().start, 65.5)
        XCTAssertEqual(row().title, "Title")
        XCTAssertEqual(row().artist, "Band")
        XCTAssertEqual(row().imageURL, "https://node.example/a.jpg")
        XCTAssertEqual(row().time, playTimeText(seconds: 65.5))
        XCTAssertEqual(row().spokenTime, playTimeSpoken(seconds: 65.5, language: "en"))
    }

    /// An indexed song with no recipient has the state `.unknown` and its own title.
    func testOnlyTheUnknownTitleIsMuted() {
        XCTAssertFalse(row().isTitleMuted)
        XCTAssertTrue(row(isTitleUnknown: true).isTitleMuted)
    }

    func testAnEmptyArtistGivesNoArtist() {
        XCTAssertNil(row(artist: "").artist)
    }
}
