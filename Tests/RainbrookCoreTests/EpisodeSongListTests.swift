import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class EpisodeSongListTests: XCTestCase {
    private func song(_ split: UInt32, start: Double, state: EpisodeSongState = .known, title: String? = "Title",
                      artist: String? = "Band", imageUrl: String? = nil) -> EpisodeSongRow {
        EpisodeSongRow(split: split, start: start, title: title, artist: artist, imageUrl: imageUrl, state: state)
    }

    private func list(_ rows: [EpisodeSongRow], at position: Double = 0) -> EpisodeSongList {
        EpisodeSongList(rows: rows, position: position, language: "en")
    }

    func testOneRowForEachSplitInTheSequenceOfTheStartTimes() {
        let shown = list([song(1, start: 65.5, imageUrl: "https://node.example/a.jpg"), song(0, start: 10)])

        XCTAssertEqual(shown.rows.map(\.split), [0, 1])
        XCTAssertEqual(shown.rows.map(\.start), [10, 65.5])
        XCTAssertEqual(shown.rows.last?.title, "Title")
        XCTAssertEqual(shown.rows.last?.artist, "Band")
        XCTAssertEqual(shown.rows.last?.imageURL, "https://node.example/a.jpg")
        XCTAssertEqual(shown.rows.last?.time, playTimeText(seconds: 65.5))
        XCTAssertEqual(shown.rows.last?.spokenTime, playTimeSpoken(seconds: 65.5, language: "en"))
        XCTAssertEqual(shown.rows.map(\.isTitleMuted), [false, false])
    }

    func testAnUnknownSongHasTheMutedTitleAndASongThatIsNotReadHasNoTitle() {
        let shown = list([
            song(0, start: 1, state: .unknown, title: nil, artist: nil),
            song(1, start: 2, state: .reading, title: nil, artist: nil),
            song(2, start: 3, state: .failed, title: nil, artist: nil),
        ])

        XCTAssertEqual(shown.rows.map(\.title), ["Unknown song", nil, nil])
        XCTAssertEqual(shown.rows.map(\.isTitleMuted), [true, false, false])
        XCTAssertEqual(shown.rows.map(\.time), [1, 2, 3].map { playTimeText(seconds: $0) })
    }

    /// The crate gives `.unknown` with a title to an indexed song that has no recipient.
    func testAnIndexedSongWithNoRecipientKeepsItsTitle() {
        let shown = list([song(0, start: 1, state: .unknown)])

        XCTAssertEqual(shown.rows.map(\.title), ["Title"])
        XCTAssertEqual(shown.rows.map(\.artist), ["Band"])
        XCTAssertEqual(shown.rows.map(\.isTitleMuted), [false])
    }

    func testAnEmptyArtistGivesNoArtist() {
        XCTAssertNil(list([song(0, start: 1, artist: "")]).rows.first?.artist)
    }

    func testTheIndexIsTheLastSongThatStarted() {
        let rows = [song(0, start: 10), song(1, start: 20)]

        XCTAssertNil(list(rows, at: 0).currentIndex)
        XCTAssertNil(list(rows, at: 9).currentIndex)
        XCTAssertEqual(list(rows, at: 10).currentIndex, 0)
        // A position between two payable ranges is in the navigation range of the song before it.
        XCTAssertEqual(list(rows, at: 19).currentIndex, 0)
        XCTAssertEqual(list(rows, at: 500).currentIndex, 1)
    }

    func testAPositionJustBeforeAStartGivesThatSong() {
        let rows = [song(0, start: 10), song(1, start: 20)]

        XCTAssertEqual(list(rows, at: 19.999).currentIndex, 1)
        XCTAssertEqual(list(rows, at: 9.999).currentIndex, 0)
    }

    func testAMoveChangesOnlyTheIndex() {
        let rows = [song(0, start: 10), song(1, start: 20)]
        var shown = list(rows)

        shown.move(to: 25)

        XCTAssertEqual(shown, list(rows, at: 25))
    }

    func testTheButtonText() {
        let rows = [song(0, start: 10), song(1, start: 20)]

        XCTAssertEqual(list(rows, at: 0).buttonText, "Songs")
        XCTAssertEqual(list(rows, at: 20).buttonText, "Song 2 of 2")
    }

    func testTheMarksAreTheStartsDividedByTheDuration() {
        let shown = list([song(0, start: 0), song(1, start: 25), song(2, start: 100), song(3, start: 120)])

        XCTAssertEqual(shown.markFractions(duration: 100), [0, 0.25], "A start at or after the duration has no mark.")
        XCTAssertEqual(shown.markFractions(duration: 0), [])
        XCTAssertEqual(shown.markFractions(duration: -1), [])
        XCTAssertEqual(shown.markFractions(duration: .infinity), [])
        XCTAssertEqual(shown.markFractions(duration: .nan), [])
        XCTAssertEqual(shown.markFractions(duration: nil), [])
    }

    func testTheEmptyListHasNoRows() {
        XCTAssertTrue(EpisodeSongList.empty.rows.isEmpty)
        XCTAssertNil(EpisodeSongList.empty.currentIndex)
    }
}
