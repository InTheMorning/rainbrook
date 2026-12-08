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

final class PrivateFeedLibraryTests: XCTestCase {
    func testAddUsesLocalKeysAndStoresTheParsedValues() throws {
        let feed = try PrivateFeedVector.parsed(0)
        var next = 0
        let release = LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url), makeKey: {
            next += 1
            return UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", next))!
        })
        var contents = LibraryContents()
        contents.add(release)
        XCTAssertTrue(release.isPrivate)
        XCTAssertEqual(release.feedGuid, "private:00000000-0000-4000-8000-000000000001")
        XCTAssertEqual(Set([release.feedGuid] + release.tracks.map(\.trackGuid)).count, 3)
        XCTAssertTrue(release.tracks.allSatisfy { $0.trackGuid.hasPrefix("private:") && $0.feedGuid == release.feedGuid })
        XCTAssertEqual(release.title, feed.title)
        XCTAssertEqual(release.artist, feed.author)
        XCTAssertEqual(release.podcastGuid, feed.feedGuid)
        XCTAssertEqual(release.tracks.map(\.title), feed.items.map { $0.title ?? "" })
        XCTAssertEqual(release.tracks[0].durationSeconds, 185)
        XCTAssertEqual(release.tracks.map { $0.audioURL.absoluteString }, feed.items.map(\.enclosure.url))
        XCTAssertEqual(contents.allTracks.count, 2)
    }

    func testOldFileMeansIndexAndSamePublishedGuidDoesNotMerge() throws {
        let json = #"{"releases":[{"feedGuid":"11111111-1111-4111-8111-111111111111","title":"Index","artist":"Band","typeWord":"Album","tracks":[]}],"singleTracks":[{"feedGuid":"f","trackGuid":"t","title":"T","artist":"A","releaseTitle":"R","typeWord":"Album","audioURL":"https://example.com/t"}]}"#
        var contents = try JSONDecoder().decode(LibraryContents.self, from: Data(json.utf8))
        XCTAssertFalse(contents.releases[0].isPrivate)
        XCTAssertFalse(contents.singleTracks[0].isPrivate)
        let feed = try PrivateFeedVector.parsed(0)
        contents.add(LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url)))
        contents.add(LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url)))
        XCTAssertEqual(contents.releases.count, 3)
    }

    func testStoreKeepsSourceBlocksAndShowWords() throws {
        let feed = try PrivateFeedVector.parsed(1)
        let source = PrivateFeedSource(url: feed.url, etag: "tag", lastModified: "date",
                                       lastFetch: Date(timeIntervalSince1970: 5000), lastResult: .added)
        let release = LibraryRelease(privateFeed: feed, source: source)
        let contents = LibraryContents(releases: [release], singleTracks: [release.tracks[0]])
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = LibraryStore(fileURL: file)
        try store.write(contents)
        XCTAssertEqual(store.read(), contents)
        XCTAssertEqual(release.typeWord, "Show")
        XCTAssertEqual(release.tracks[0].typeWord, "Episode")
        var music = try PrivateFeedVector.parsed(0)
        music.author = nil
        music.items = music.items.map { item in var item = item; item.author = nil; return item }
        let unnamed = LibraryRelease(privateFeed: music, source: source)
        XCTAssertTrue(PrivateFeedText.row(unnamed).secondLine.contains("Unknown artist"))
        XCTAssertTrue(PrivateFeedText.row(unnamed.tracks[0]).secondLine.hasPrefix("Unknown artist"))
        XCTAssertEqual(LibraryLists.releases(contents, sort: .aToZ).count, 1)
        XCTAssertTrue(LibraryLists.tracks(contents, sort: .aToZ).isEmpty)
        XCTAssertTrue(LibraryArtists.rows(contents, follows: FollowList(), sort: .aToZ).isEmpty)
        XCTAssertTrue(LibraryArtists.missingFeedGuids(contents).isEmpty)
        let row = PrivateFeedText.row(release)
        XCTAssertTrue(row.isPrivate)
        XCTAssertEqual(row.mark, "Private")
        XCTAssertTrue(row.secondLine.hasPrefix("Show"))
        let noAuthor = try PrivateFeedVector.parsed(2)
        let episode = LibraryRelease(privateFeed: noAuthor, source: source).tracks[0]
        XCTAssertEqual(PrivateFeedText.row(episode).secondLine, noAuthor.title)
        XCTAssertEqual(PrivateFeedText.row(release.tracks[0]).secondLine, "Host Name · Talk Show")
    }

    func testRefreshKeepsMatchedKeysAndDownloadsInFeedOrder() throws {
        var feed = try PrivateFeedVector.parsed(0)
        let source = PrivateFeedSource(url: feed.url)
        let old = LibraryRelease(privateFeed: feed, source: source)
        var added = feed.items[0]
        added.guid = "new"
        feed.items = [feed.items[1], added]
        let refreshed = old.refreshed(privateFeed: feed, source: source, downloadedTrackKeys: [])
        XCTAssertEqual(refreshed.feedGuid, old.feedGuid)
        XCTAssertEqual(refreshed.tracks[0].trackGuid, old.tracks[1].trackGuid)
        XCTAssertNotEqual(refreshed.tracks[1].trackGuid, old.tracks[0].trackGuid)
        XCTAssertEqual(refreshed.tracks.map(\.match), ["t2", "new"])
        let kept = old.refreshed(privateFeed: feed, source: source, downloadedTrackKeys: [old.tracks[0].trackGuid])
        XCTAssertEqual(kept.tracks.map(\.match), ["t2", "new", "t1"])
        XCTAssertEqual(kept.tracks.last?.trackGuid, old.tracks[0].trackGuid)
    }

    func testValueAndBoostRecordUseOnlyPublishedIdentifiers() throws {
        for index in [0, 5, 7] {
            var feed = try PrivateFeedVector.payable(index)
            if index == 5 { feed.valueBlocks = try PrivateFeedVector.payable(0).valueBlocks }
            let release = LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url))
            let restored = try JSONDecoder().decode(LibraryRelease.self, from: JSONEncoder().encode(release))
            let play = try XCTUnwrap(restored.tracks[0].valuePlay(playID: UUID()))
            XCTAssertFalse(play.destinations.isEmpty)
            let blocks = feed.items[0].valueBlocks.isEmpty ? feed.valueBlocks : feed.items[0].valueBlocks
            XCTAssertEqual(play.destinations, blocks.flatMap(\.recipients).compactMap { recipient in
                payableDestination(route: RelayRoute(kind: recipient.routeType, address: recipient.address,
                    name: recipient.name, split: recipient.split.flatMap(Double.init), fee: recipient.fee,
                    customKey: recipient.customKey, customValue: recipient.customValue))
            })
            XCTAssertEqual(play.feedGuid, feed.feedGuid ?? "")
            XCTAssertEqual(play.itemGuid, feed.items[0].guid ?? "")
            let payload = try XCTUnwrap(restored.tracks[0].valuePayload(playID: UUID()))
            XCTAssertEqual(payload.feedGuid, feed.feedGuid)
            XCTAssertEqual(payload.itemGuid, feed.items[0].guid)
            let part = try XCTUnwrap(BoostSplit.parts(amountSats: 100, destinations: payload.destinations).first)
            let data = BoostRecord.json(part: part, payload: payload, totalSats: 100,
                                        sender: BoostSender(message: nil, senderName: nil, appName: "Rainbrook"),
                                        context: BoostContext(action: .boost, uuid: UUID(), stationName: nil))
            let text = String(decoding: data, as: UTF8.self)
            XCTAssertFalse(text.contains("private:"))
            XCTAssertFalse(text.contains("example.com"))
            XCTAssertFalse(text.contains("secret"))
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
            XCTAssertEqual(object["guid"] as? String, feed.feedGuid)
        }
    }

    func testMissingItemGuidNeverUsesEnclosureInPlayAndMissingTitleHasFallback() throws {
        var feed = try PrivateFeedVector.payable(0)
        feed.title = nil
        feed.items[0].guid = nil
        let release = LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url))
        XCTAssertEqual(release.title, "Untitled feed")
        XCTAssertEqual(release.tracks[0].match, feed.items[0].enclosure.url)
        XCTAssertEqual(release.tracks[0].valuePlay(playID: UUID())?.itemGuid, "")
        let payload = try XCTUnwrap(release.tracks[0].valuePayload(playID: UUID()))
        XCTAssertNil(payload.itemGuid)
        let part = try XCTUnwrap(BoostSplit.parts(amountSats: 100, destinations: payload.destinations).first)
        let data = BoostRecord.json(part: part, payload: payload, totalSats: 100,
                                    sender: BoostSender(message: nil, senderName: nil, appName: "Rainbrook"),
                                    context: BoostContext(action: .boost, uuid: UUID(), stationName: nil))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNil(object["episode_guid"])
        feed = try PrivateFeedVector.parsed(6)
        let noValue = LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url))
        XCTAssertTrue(try XCTUnwrap(noValue.tracks[0].valuePlay(playID: UUID())).destinations.isEmpty)
    }
}
