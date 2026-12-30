import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0175.
final class EpisodeRowTextTests: XCTestCase {
    private let utc = TimeZone(identifier: "UTC")!
    private let us = Locale(identifier: "en_US")
    private let time: Int64 = 1_694_656_819

    func testOnlyAnEpisodeWithADateGivesADate() {
        XCTAssertEqual(EpisodeRowText.date(group: .podcast, pubDate: time, locale: us, timeZone: utc), "Sep 14, 2023")
        XCTAssertNil(EpisodeRowText.date(group: .podcast, pubDate: nil, locale: us, timeZone: utc))
        XCTAssertNil(EpisodeRowText.date(group: .music, pubDate: time, locale: us, timeZone: utc))
    }

    func testTheDateIsAfterTheTypeWordAndAMissingItemIsAbsent() {
        func line(_ typeWord: String?, _ date: String?, _ credit: String) -> String {
            EpisodeRowText.items(typeWord: typeWord, date: date, credit: credit).map(\.text)
                .joined(separator: TrackRowLines.separator)
        }
        XCTAssertEqual(line("Episode", "Sep 14, 2023", "Host"), "Episode · Sep 14, 2023 · Host")
        XCTAssertEqual(line("Episode", nil, "Host"), "Episode · Host")
        XCTAssertEqual(line(nil, "Sep 14, 2023", "Host · Show"), "Sep 14, 2023 · Host · Show")
        XCTAssertEqual(line(nil, nil, "Host · Show"), "Host · Show")
        XCTAssertEqual(line(nil, "Sep 14, 2023", ""), "Sep 14, 2023")
        XCTAssertEqual(line("", nil, ""), "")
    }

    func testTheShowPageRowKeepsTheDurationAfterTheDate() {
        let row = TrackRowLines(layout: .oneRelease, number: 1, artist: nil, date: "Sep 14, 2023", durationSeconds: 600)
        XCTAssertEqual(row.secondLine, "Sep 14, 2023 · 10:00")
        XCTAssertEqual(TrackRowLines(layout: .oneRelease, number: 1, artist: nil, durationSeconds: 600).secondLine, "10:00")
    }

    func testOnlyTheShowPageGivesTheDateOfAnEpisode() {
        func text(_ group: MediumGroup, _ kind: FeedPageKind) -> String? {
            let item = FeedPageItem(isExplicit: false, group: group, feedGuid: "f", trackGuid: "t", title: "T", artist: nil,
                                    imageUrl: nil, audioUrl: "https://example.org/a.mp3", candidates: [], versions: [],
                                    durationSecs: nil, pubDate: time)
            let row = FeedPageRow(playBlock: nil, isExplicit: false, id: 0, feedGuid: "f", trackGuid: "t", title: "T", titleIsFallback: false,
                                  artist: nil, artistIsFallback: false, durationSecs: nil, imageUrl: nil, pending: false,
                                  item: item, queueIndex: 0)
            return FeedPageRowText(row: row, kind: kind, locale: us, timeZone: utc).date
        }
        XCTAssertEqual(text(.podcast, .release), "Sep 14, 2023")
        XCTAssertNil(text(.music, .release))
        XCTAssertNil(text(.podcast, .publicPlaylist))
    }
}
