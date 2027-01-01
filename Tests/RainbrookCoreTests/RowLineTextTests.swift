import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class RowLineTextTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!
    private let us = Locale(identifier: "en_US")
    private let date: Int64 = 1_694_656_819

    private func format(_ line: RowLine) -> RowLineText {
        RowLineText(line, locale: us, timeZone: utc, language: "en")
    }

    func testEachPartHasScreenTextAndSpokenText() {
        let cases: [(RowPart, String?)] = [
            (.type(word: "Album"), "Album"),
            (.date(unixSecs: date, part: .day), "Sep 14, 2023"),
            (.date(unixSecs: date, part: .year), "2023"),
            (.state(word: "Claim"), "Claim"),
            (.credit(text: "Artist", fallback: false), "Artist"),
            (.feedName(text: "Feed"), "Feed"),
            (.itemTitle(text: "Track title"), "Track title"),
            (.count(kind: .track, value: 2, text: "2 tracks"), "2 tracks"),
            (.duration(secs: 185), "3:05"),
            (.timeLeft(text: "2 minutes left"), "2 minutes left"),
            (.played(word: "Played"), "Played"),
            (.dateRange(oldest: date, newest: date + 86_400),
             PageHeaderText.singlesSpan(oldest: date, newest: date + 86_400, locale: us, timeZone: utc, language: "en")),
            (.liveNow(word: "Live now"), "Live now"),
            (.startTime(unixSecs: date), nil)
        ]
        for (part, visible) in cases {
            let text = format(RowLine(dot: nil, parts: [part]))
            XCTAssertEqual(text.parts.first?.visible, visible)
            switch part {
            case .duration(let seconds):
                XCTAssertEqual(text.parts.first?.style, .duration)
                XCTAssertEqual(text.parts.first?.spoken, playTimeSpoken(seconds: Double(seconds), language: "en"))
            case .startTime(let seconds):
                XCTAssertEqual(text.parts.first?.style, .startTime(seconds))
                XCTAssertNil(text.parts.first?.spoken)
            default:
                XCTAssertEqual(text.parts.first?.spoken, visible)
            }
        }
    }

    func testFallbackCreditAndSeparators() {
        let dot = RowLineDot(color: .track, hollow: true)
        let text = format(RowLine(dot: dot, parts: [.type(word: "Track"), .credit(text: "Unknown artist", fallback: true)]))
        XCTAssertEqual(text.dot, dot)
        XCTAssertEqual(text.parts.map(\.style), [.plain, .fallbackCredit])
        XCTAssertEqual(text.visible, "Track · Unknown artist")
        XCTAssertEqual(text.spoken, "Track, Unknown artist")
    }

    func testPlainLineKeepsItsText() throws {
        let line = try XCTUnwrap(RowLineText.plain("Title · detail").first)
        XCTAssertEqual(line.parts.count, 1)
        XCTAssertEqual(format(line).spoken, "Title · detail")
        XCTAssertTrue(RowLineText.plain("").isEmpty)
    }

    func testLibraryTrackLinesUseTheListContext() {
        var episode = track(.podcast)
        episode.pubDate = date
        XCTAssertEqual(episode.rowLines(in: .libraryTracks, language: "en").flatMap(\.parts),
                       [.credit(text: "Artist", fallback: false), .duration(secs: 185)])
        XCTAssertEqual(episode.rowLines(in: .libraryEpisodes, language: "en").map { format($0).visible },
                       ["Feed", "Sep 14, 2023 · 3:05"])
        XCTAssertEqual(episode.rowLines(in: .searchLibrary, language: "en").map { format($0).visible },
                       ["Episode · Feed", "Sep 14, 2023 · 3:05"])
        XCTAssertEqual(episode.rowLines(in: .showPage, language: "en").map { format($0).visible },
                       ["Sep 14, 2023 · 3:05"])
    }

    func testLibraryEpisodeLayoutUsesTheListAndItemGroup() {
        let episode = track(.podcast)
        var privateEpisode = track(.music)
        privateEpisode.source = #"{"privateFeed":{"url":"https://example.org/feed"}}"#
        privateEpisode.typeWord = "Episode"
        for list in [RowList.libraryEpisodes, .showPage, .searchLibrary] {
            XCTAssertEqual(episode.rowLayout(in: list), .episode)
            XCTAssertEqual(privateEpisode.rowLayout(in: list), .episode)
            XCTAssertNil(track(.music).rowLayout(in: list))
        }
        XCTAssertNil(episode.rowLayout(in: .libraryTracks))
        for item in [episode, privateEpisode, track(.music)] {
            XCTAssertEqual(item.rowLayout(in: .playlistPage), .manyReleases)
        }
        XCTAssertEqual(episode.listeningLook, RowListeningLook(progress: nil, played: false))
    }

    func testEpisodeListeningStatesSupplyTheDetailsLine() throws {
        let cases: [(RowListening, Int64?, Double?, Bool, RowLineText.Part.Style, String?, String?)] = [
            (.notStarted, 3_600, nil, false, .duration, "1:00:00", nil),
            (.started(positionSecs: 960), 3_600, 960.0 / 3_600, false, .timeLeft, "44 min left", nil),
            (.played, 3_600, nil, true, .played, "Played", "checkmark"),
            (.started(positionSecs: 960), nil, nil, false, .date, "Sep 14, 2023", nil)
        ]
        for (state, duration, progress, played, style, visible, symbol) in cases {
            let item = RowItem(kind: .episode, feedTitle: "Show", date: date, durationSecs: duration, listening: state)
            XCTAssertEqual(rowListeningLook(item: item), RowListeningLook(progress: progress, played: played))
            let lines = rowLines(list: .libraryEpisodes, item: item, language: "en").map(format)
            XCTAssertEqual(lines.count, 2)
            XCTAssertEqual(lines.first?.lineLimit(isAccessibilitySize: false, isTile: false), 1)
            XCTAssertNil(lines.first?.lineLimit(isAccessibilitySize: true, isTile: false))
            let details = try XCTUnwrap(lines.last)
            XCTAssertNil(details.lineLimit(isAccessibilitySize: false, isTile: false))
            let part = try XCTUnwrap(details.parts.last)
            XCTAssertEqual(part.style, style)
            XCTAssertEqual(part.visible, visible)
            XCTAssertEqual(part.usesAccent, style == .timeLeft || style == .played)
            XCTAssertEqual(part.symbol, symbol)
            if played { XCTAssertEqual(details.spoken, "Sep 14, 2023, Played") }
            if duration == nil { XCTAssertEqual(details.parts.map(\.style), [.date]) }
        }
    }

    func testOnlyAnEpisodeOnAShowPageHasADate() {
        var episode = track(.podcast)
        XCTAssertEqual(episode.rowLines(in: .showPage, language: "en").map { format($0).visible }, ["3:05"])
        episode.pubDate = date
        XCTAssertEqual(episode.rowLines(in: .playlistPage, language: "en").map { format($0).visible }, ["Artist · 3:05"])
        var song = track(.music)
        song.pubDate = date
        XCTAssertEqual(song.rowLines(in: .releasePage, language: "en").map { format($0).visible }, ["3:05"])
    }

    /// The crate stores a private show and its episodes in the music group.
    func testAPrivateEpisodeHasItsDateOnTheShowPage() {
        let source = #"{"privateFeed":{"url":"https://example.org/feed"}}"#
        var episode = track(.music)
        episode.source = source
        episode.typeWord = "Episode"
        episode.pubDate = date
        var show = release(.music, tracks: [episode])
        show.source = source
        show.typeWord = "Show"
        XCTAssertTrue(show.isShow)
        XCTAssertEqual(show.storedRows(showExplicit: true, language: "en").first?.lines.map { format($0).visible },
                       ["Sep 14, 2023 · 3:05"])
        XCTAssertFalse(release(.music, tracks: []).isShow)
    }

    func testPrivateTrackUsesThePlaylistContext() {
        var saved = track(.music)
        saved.source = #"{"privateFeed":{"url":"https://example.org/feed"}}"#
        XCTAssertTrue(saved.isPrivate)
        XCTAssertEqual(saved.rowLines(in: .playlistPage, language: "en").map { format($0).visible },
                       ["Artist · 3:05"])
    }

    func testLibraryReleaseGivesTheMatchedTrackItsOwnLine() {
        var album = release(.music, tracks: [])
        let lines = album.rowLines(in: .searchLibrary, matchedTrack: "Match", language: "en")
        XCTAssertEqual(lines.map { format($0).visible }, ["Album · Artist", "Match"])
        XCTAssertEqual(lines.first?.dot, RowLineDot(color: .feed, hollow: false))
        XCTAssertEqual(album.rowLines(in: .libraryReleases, language: "en").map { format($0).visible }, ["Album · Artist"])
        album.artistInputs = LibraryArtistInputs(releaseArtist: "Artist", releaseArtistSource: "placeholder", publishers: [])
        XCTAssertEqual(album.rowLines(in: .libraryReleases, language: "en").first?.parts.last,
                       .credit(text: "Unknown artist", fallback: true))
    }

    /// musicindex ADR 0180 R-ROWTEXT-4: a show in **In your Library** of Search gives the matched episode.
    func testLibraryShowGivesTheMatchedEpisodeItsOwnLine() {
        var show = release(.podcast, tracks: [])
        show.typeWord = "Show"
        let plain = show.rowLines(in: .searchLibrary, language: "en").map { format($0).visible }
        XCTAssertFalse(plain.isEmpty)
        XCTAssertEqual(show.rowLines(in: .searchLibrary, matchedTrack: "Match", language: "en").map { format($0).visible },
                       plain + ["Match"])
    }

    func testLibraryShowUsesTheAuthor() {
        var show = LibraryShowRow(isExplicit: false, feedGuid: "f", title: "Show", artist: "Author", artworkUrl: nil,
                                  isSavedShow: true, episodeCount: 2)
        XCTAssertEqual(show.rowLines(language: "en").map { format($0).visible }, ["Author"])
        show.artist = ""
        XCTAssertTrue(show.rowLines(language: "en").isEmpty)
    }

    func testPersonalPlaylistUsesOnlyTheCount() {
        let saved = track(.music)
        let entries = ["1", "2"].map { PersonalPlaylistEntry(id: $0, track: saved) }
        let playlist = PersonalPlaylist(id: "p", name: "Playlist", created: 0, entries: entries)
        XCTAssertEqual(playlist.rowLines(language: "en").flatMap(\.parts), [.count(kind: .track, value: 2, text: "2 tracks")])
    }

    func testFeedLiveRowGivesTheTitle() {
        for state in [StationRowState.liveNow, .next(startUnix: date)] {
            let live = FeedLiveRow(state: state, liveItemGuid: "live", title: "Live title", candidates: [], playItem: nil)
            XCTAssertEqual(live.rowLines(language: "en").flatMap(\.parts), [.itemTitle(text: "Live title")])
        }
    }

    func testStoredRowsUseThePageContext() {
        var episode = track(.podcast)
        episode.pubDate = date
        let show = release(.podcast, tracks: [episode])
        let album = release(.music, tracks: [track(.music)])
        let showRow = show.storedRows(showExplicit: true, language: "en").first
        let albumRow = album.storedRows(showExplicit: true, language: "en").first
        XCTAssertEqual(showRow?.lines.map { format($0).visible }, ["Sep 14, 2023 · 3:05"])
        XCTAssertEqual(albumRow?.lines.map { format($0).visible }, ["3:05"])
        XCTAssertEqual(showRow?.listening, RowListeningLook(progress: nil, played: false))
        XCTAssertEqual(albumRow?.listening, RowListeningLook(progress: nil, played: false))
    }

    private func track(_ group: MediumGroup) -> LibraryTrack {
        LibraryTrack(group: group, feedGuid: "f", trackGuid: "t", title: "Title", artist: "Artist",
                     releaseTitle: "Feed", typeWord: "Album", durationSeconds: 185,
                     audioURL: URL(string: "https://example.org/t")!)
    }

    private func release(_ group: MediumGroup, tracks: [LibraryTrack]) -> LibraryRelease {
        LibraryRelease(group: group, feedGuid: "f", title: "Feed", artist: "Artist", typeWord: "Album", tracks: tracks)
    }
}
