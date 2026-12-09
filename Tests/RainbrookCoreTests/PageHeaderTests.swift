import Foundation
import XCTest
@testable import RainbrookCore

final class PageHeaderTests: XCTestCase {
    func testActionsForEveryKindAndCondition() {
        let expected: [(PageHeader.Kind, [PageHeader.Action])] = [
            (.artist, [.follow, .supportLinks]),
            (.release, [.play, .library, .autoBoost, .supportLinks, .more]),
            (.publicPlaylist, [.play, .follow, .supportLinks, .more]),
            (.curator, [.follow, .supportLinks]),
            (.personalPlaylist, [.play, .more])
        ]
        for (kind, all) in expected {
            for canPlay in [false, true] {
                for hasFunding in [false, true] {
                    let actions = all.filter { ($0 != .play || canPlay) && ($0 != .supportLinks || hasFunding) }
                    XCTAssertEqual(PageHeader.actions(kind: kind, canPlay: canPlay, hasFunding: hasFunding), actions)
                }
            }
        }
    }

    func testTypeWordsAndArtworkShape() {
        let words: [String?] = ["Artist", nil, "Playlist", "Curator", "Your playlist · on this iPhone"]
        for (kind, word) in zip(PageHeader.Kind.allCases, words) {
            XCTAssertEqual(PageHeader.typeWord(kind: kind), word)
            XCTAssertEqual(PageHeader.artIsRound(kind: kind), kind == .artist || kind == .curator)
        }
        // musicindex ADR 0122 R-CLIENT-2: the binding gives the word. The cases of musicindex-lib test the rule.
        XCTAssertEqual(PageHeader.typeWord(kind: .release, releaseKind: "ep", trackCount: 1), "EP")
        XCTAssertEqual(PageHeader.typeWord(kind: .release, releaseKind: nil, trackCount: 1), "Single")
        XCTAssertEqual(PageHeader.typeWord(kind: .release, releaseKind: "unknown", trackCount: 3), "Album")
    }

    func testSubtitlesWithAndWithoutPublisherRoute() throws {
        for hasPublisher in [false, true] {
            var object: [String: Any] = ["feed_guid": "f", "title": "Title", "release_artist": "Artist",
                                         "publisher_feed_title": "Curator"]
            if hasPublisher { object["publisher_feed_guid"] = "publisher" }
            let data = try JSONSerialization.data(withJSONObject: object)
            let feed = try JSONDecoder().decode(FeedResponse.self, from: data)
            for kind in PageHeader.Kind.allCases {
                let subtitle = PageHeader.subtitle(kind: kind, feed: feed)
                switch kind {
                case .release:
                    XCTAssertEqual(subtitle?.text, "Artist")
                    XCTAssertEqual(subtitle?.route, hasPublisher ? .artistPublisher(feedGuid: "publisher", name: "Artist") : nil)
                case .publicPlaylist:
                    XCTAssertEqual(subtitle?.text, "Curator")
                    XCTAssertEqual(subtitle?.route, hasPublisher ? .curator(feedGuid: "publisher", name: "Curator") : nil)
                default: XCTAssertNil(subtitle)
                }
            }
        }
        let empty = try JSONDecoder().decode(FeedResponse.self, from: Data(#"{"feed_guid":"f","title":"Title"}"#.utf8))
        XCTAssertNil(PageHeader.subtitle(kind: .release, feed: empty))
        XCTAssertNil(PageHeader.subtitle(kind: .publicPlaylist, feed: empty))
    }
}
