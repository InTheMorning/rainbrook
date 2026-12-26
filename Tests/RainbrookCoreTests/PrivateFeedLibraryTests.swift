import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

struct PrivateFeedVector: Decodable {
    let name: String
    let url: String
    let feed: String
    let expected: Expected
    struct Expected: Decodable { let error: String? }

    static func all() throws -> [Self] {
        struct Document: Decodable { let cases: [PrivateFeedVector] }
        let url = Bundle.module.url(forResource: "private-feed-cases", withExtension: "json", subdirectory: "Vectors")!
        return try JSONDecoder().decode(Document.self, from: Data(contentsOf: url)).cases
    }

    static func parsed(_ index: Int) throws -> PrivateFeed {
        let vector = try all()[index]
        return try parsePrivateFeed(text: vector.feed, url: vector.url)
    }

    /// The shared cases use abbreviated node addresses. Boost tests need full node addresses.
    static func payable(_ index: Int) throws -> PrivateFeed {
        var feed = try parsed(index)
        func fullAddresses(_ blocks: [PrivateFeedValueBlock]) -> [PrivateFeedValueBlock] {
            blocks.map { block in
                var block = block
                block.recipients = block.recipients.map { recipient in
                    var recipient = recipient
                    if recipient.routeType == "node" {
                        recipient.address = "02babb6a65ccd4c11caac12edbaa77659826c12a9b7fba6bdc00da6dd8b5b5cc01"
                    }
                    return recipient
                }
                return block
            }
        }
        feed.valueBlocks = fullAddresses(feed.valueBlocks)
        feed.items = feed.items.map { item in
            var item = item
            item.valueBlocks = fullAddresses(item.valueBlocks)
            return item
        }
        return feed
    }
}

extension PrivateFeedSource {
    init(url: String, etag: String? = nil, lastModified: String? = nil,
         lastFetch: Date? = nil, lastResult: PrivateFeedFetchResult? = nil) {
        self.init(url: url, etag: etag, lastModified: lastModified,
                  lastFetch: lastFetch?.timeIntervalSinceReferenceDate, lastResult: lastResult)
    }
}

extension LibraryRelease {
    init(privateFeed feed: PrivateFeed, source: PrivateFeedSource, makeKey: () -> UUID = UUID.init) {
        let model = MusicIndexFFI.LibraryModel()
        _ = try! model.update(event: .addPrivateFeed(feed: feed, source: source, releaseId: makeKey().uuidString,
                                                    trackIds: feed.items.map { _ in makeKey().uuidString }))
        self = model.view(language: "en").releases[0]
    }
}

final class PrivateFeedLibraryTests: XCTestCase {
    func testValueAndBoostRecordUseOnlyPublishedIdentifiers() throws {
        for index in [0, 5, 7] {
            var feed = try PrivateFeedVector.payable(index)
            if index == 5 { feed.valueBlocks = try PrivateFeedVector.payable(0).valueBlocks }
            let release = LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url))
            let restored = libraryFixture(releases: [release]).releases[0]
            let play = try XCTUnwrap(privateValuePlay(track: restored.tracks[0], playId: UUID().uuidString))
            XCTAssertFalse(play.destinations.isEmpty)
            let payload = try XCTUnwrap(privateValuePayload(track: restored.tracks[0], playId: UUID().uuidString))
            let part = try XCTUnwrap(boostParts(amountSats: 100, destinations: payload.destinations).first)
            let text = boostRecordJson(part: part, payload: payload, totalSats: 100,
                                        sender: BoostSender(message: nil, senderName: nil, appName: "Rainbrook", appVersion: nil),
                                        context: BoostContext(action: .boost, uuid: UUID().uuidString, show: nil, songFeedTitle: nil, feed: nil, positionSeconds: nil))
            XCTAssertFalse(text.contains("private:"))
            XCTAssertFalse(text.contains("example.com"))
            XCTAssertFalse(text.contains("secret"))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
            XCTAssertEqual(object["guid"] as? String, feed.feedGuid)
        }
    }

}
