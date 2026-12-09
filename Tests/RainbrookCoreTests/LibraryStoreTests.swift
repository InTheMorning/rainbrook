import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryStoreTests: XCTestCase {
    private func track(_ guid: String, feed: String = "release") -> LibraryTrack {
        LibraryTrack(
            feedGuid: feed, trackGuid: guid, title: "Track \(guid)", artist: "Artist",
            releaseTitle: "Release", typeWord: "Track", releaseDate: Date(timeIntervalSince1970: 100),
            durationSeconds: 123, artworkURL: URL(string: "https://example.org/art.jpg"),
            audioURL: URL(string: "https://example.org/\(guid).mp3")!
        )
    }

    private func release(_ tracks: [LibraryTrack], title: String = "Release", feed: String = "release") -> LibraryRelease {
        LibraryRelease(
            feedGuid: feed, title: title, artist: "Artist", typeWord: "Album",
            releaseDate: Date(timeIntervalSince1970: 100),
            artworkURL: URL(string: "https://example.org/art.jpg"), tracks: tracks
        )
    }

    func testLibraryTrackUsesItemFieldsAndReleaseFallbacks() throws {
        let release = FeedPageRelease(feedGuid: "release", title: "Release title", releaseDate: 123,
                                      imageUrl: "https://example.org/release.jpg", releaseKind: "ep", trackCount: 2,
                                      typeWord: "EP", releaseArtist: "Release artist",
                                      releaseArtistSource: "itunes_author", publishers: [])
        let item = QueueItem(
            feedGuid: "release", trackGuid: "track", title: "Track title", artist: "Track artist",
            imageURL: URL(string: "https://example.org/track.jpg"),
            audioURL: URL(string: "https://example.org/audio.mp3")!, durationSeconds: 12.75
        )
        let track = try XCTUnwrap(LibraryTrack(item: item.feedPageItem, release: release))
        XCTAssertEqual(track.feedGuid, item.feedGuid)
        XCTAssertEqual(track.trackGuid, item.trackGuid)
        XCTAssertEqual(track.title, item.title)
        XCTAssertEqual(track.artist, item.artist)
        XCTAssertEqual(track.artworkURL, item.imageURL)
        XCTAssertEqual(track.audioURL, item.audioURL)
        XCTAssertEqual(track.durationSeconds, 12)
        XCTAssertEqual(track.releaseTitle, "Release title")
        XCTAssertEqual(track.typeWord, "EP")
        XCTAssertEqual(track.releaseDate, Date(timeIntervalSince1970: 123))
        let minimal = QueueItem(feedGuid: "release", trackGuid: "other", title: "Other", audioURL: item.audioURL)
        let fallback = try XCTUnwrap(LibraryTrack(item: minimal.feedPageItem, release: release))
        XCTAssertEqual(fallback.artist, "Release artist")
        XCTAssertEqual(fallback.artworkURL, release.imageUrl.flatMap(URL.init(string:)))
        XCTAssertNil(fallback.durationSeconds)
        let emptyRelease = FeedPageRelease(feedGuid: "release", title: "Minimal", releaseDate: nil,
                                           imageUrl: nil, releaseKind: nil, trackCount: 0, typeWord: nil,
                                           releaseArtist: nil, releaseArtistSource: nil, publishers: [])
        let empty = try XCTUnwrap(LibraryTrack(item: minimal.feedPageItem, release: emptyRelease))
        XCTAssertEqual(empty.artist, "")
        // musicindex ADR 0080 R-WORD-1 item 7: no stated kind and no count give no type word.
        XCTAssertEqual(empty.typeWord, "")
        XCTAssertNil(empty.releaseDate)
        XCTAssertNil(empty.artworkURL)
    }

    func testRemoveTrackKeepsOtherReleaseTracksAsSingleTracks() {
        let tracks = [track("1"), track("2"), track("3")]
        var contents = LibraryContents()
        contents.add(release(tracks))
        XCTAssertEqual(contents.allTracks, tracks)
        XCTAssertTrue(contents.contains(feedGuid: "release"))
        XCTAssertTrue(contents.contains(trackGuid: "2"))

        contents.removeTrack(trackGuid: "2")

        XCTAssertTrue(contents.releases.isEmpty)
        XCTAssertEqual(contents.singleTracks, [tracks[0], tracks[2]])
        XCTAssertEqual(contents.allTracks, [tracks[0], tracks[2]])
        XCTAssertFalse(contents.contains(trackGuid: "2"))
        XCTAssertFalse(contents.contains(feedGuid: "release"))
    }

    func testReleaseAbsorbsSingleTrackAndDuplicateAddsChangeNothing() {
        let first = track("1")
        let second = track("2")
        var contents = LibraryContents()
        contents.add(first)
        contents.add(first)
        XCTAssertEqual(contents.singleTracks, [first])
        contents.add(release([first, second]))
        contents.add(second)
        XCTAssertTrue(contents.singleTracks.isEmpty)
        XCTAssertEqual(contents.allTracks, [first, second])
    }

    func testReleaseReplacementKeepsPositionAndRemovesItsSingleTracks() {
        let first = track("1")
        let second = track("2")
        let other = release([track("3", feed: "other")], feed: "other")
        var contents = LibraryContents(releases: [release([first]), other], singleTracks: [second])
        let replacement = release([first, second], title: "Changed")
        contents.add(replacement)
        XCTAssertEqual(contents.releases, [replacement, other])
        XCTAssertTrue(contents.singleTracks.isEmpty)
        XCTAssertEqual(contents.allTracks.map(\.trackGuid), ["1", "2", "3"])
    }

    func testAllTracksRemovesDuplicateGUIDsAndKeepsReleaseOrder() {
        let first = track("1")
        let second = track("2")
        let third = track("3")
        let contents = LibraryContents(
            releases: [release([first, second, first]), release([second], feed: "other")],
            singleTracks: [second, third, third]
        )
        XCTAssertEqual(contents.allTracks, [first, second, third])
    }

    func testRemovalOfReleaseSingleTrackAndUnknownIDs() {
        let first = track("1")
        let second = track("2")
        var contents = LibraryContents(releases: [release([first])], singleTracks: [second])
        let before = contents
        contents.removeRelease(feedGuid: "unknown")
        contents.removeTrack(trackGuid: "unknown")
        XCTAssertEqual(contents, before)
        contents.removeRelease(feedGuid: "release")
        XCTAssertEqual(contents.allTracks, [second])
        contents.removeTrack(trackGuid: "2")
        XCTAssertEqual(contents, LibraryContents())
    }

    func testQueueItemKeepsPlaybackDataAndGetsANewID() {
        let source = track("1")
        let item = source.queueItem
        XCTAssertEqual(source.id, source.trackGuid)
        XCTAssertEqual(item.feedGuid, source.feedGuid)
        XCTAssertEqual(item.trackGuid, source.trackGuid)
        XCTAssertEqual(item.title, source.title)
        XCTAssertEqual(item.artist, source.artist)
        XCTAssertEqual(item.imageURL, source.artworkURL)
        XCTAssertEqual(item.audioURL, source.audioURL)
        XCTAssertEqual(item.durationSeconds, 123)
        XCTAssertNotEqual(item.id, source.queueItem.id)
        let minimal = LibraryTrack(
            feedGuid: "f", trackGuid: "t", title: "Title", artist: "Artist", releaseTitle: "Release",
            typeWord: "Track", audioURL: source.audioURL
        )
        XCTAssertNil(minimal.queueItem.durationSeconds)
        XCTAssertNil(minimal.queueItem.imageURL)
    }

    func testStoreCreatesFolderAndReadsMissingInvalidAndValidFiles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Rainbrook/library.json")
        let store = LibraryStore(fileURL: url)
        XCTAssertEqual(store.read(), LibraryContents())
        let contents = LibraryContents(releases: [release([track("1")])], singleTracks: [track("2")])
        try store.write(contents)
        XCTAssertEqual(store.read(), contents)
        try Data("bad JSON".utf8).write(to: url)
        XCTAssertEqual(store.read(), LibraryContents())
        try Data("{}".utf8).write(to: url)
        XCTAssertEqual(store.read(), LibraryContents())
        try store.write(LibraryContents())
        XCTAssertEqual(store.read(), LibraryContents())
    }

    func testGenericStoreUsesGivenEmptyValueAndReadsLibraryFormat() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("library.json")
        let fallback = LibraryContents(singleTracks: [track("fallback")])
        let generic = JSONFileStore(fileURL: url, empty: fallback)
        XCTAssertEqual(generic.read(), fallback)
        let contents = LibraryContents(releases: [release([track("1")])], singleTracks: [track("2")])
        try LibraryStore(fileURL: url).write(contents)
        XCTAssertEqual(generic.read(), contents)
        XCTAssertEqual(try JSONDecoder().decode(LibraryContents.self, from: Data(contentsOf: url)), contents)
        try generic.write(fallback)
        XCTAssertEqual(LibraryStore(fileURL: url).read(), fallback)
        try Data("{}".utf8).write(to: url)
        XCTAssertEqual(generic.read(), fallback)
    }

    func testStoreThrowsWhenParentIsAFile() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        try Data().write(to: url)
        XCTAssertThrowsError(try LibraryStore(fileURL: url.appendingPathComponent("library.json")).write(LibraryContents()))
    }
}

extension LibraryStoreTests {
    func testOldLibraryItemsDecodeAndArtistInputsRoundTrip() throws {
        let json = #"{"releases":[{"feedGuid":"r","title":"Release","artist":"Artist","typeWord":"Album","tracks":[]}],"singleTracks":[{"feedGuid":"r","trackGuid":"t","title":"Track","artist":"Track artist","releaseTitle":"Release","typeWord":"Album","audioURL":"https://example.org/t"}]}"#
        var contents = try JSONDecoder().decode(LibraryContents.self, from: Data(json.utf8))
        XCTAssertNil(contents.releases[0].artistInputs)
        XCTAssertNil(contents.singleTracks[0].artistInputs)
        let feed = try JSONDecoder().decode(FeedResponse.self, from: Data(#"{"feed_guid":"r","title":"Release","release_artist":"Release artist","release_artist_source":"itunes_author","publisher":[{"publisher_feed_guid":"p","direction":"music_to_publisher","remote_feed_title":"Artist","two_way_validated":true,"role_agreement":"both","publisher_rel":"artist","music_rel":"artist"}]}"#.utf8))
        let inputs = LibraryArtistInputs(feed: feed)
        contents.setArtistInputs(inputs, feedGuid: "r")
        let restored = try JSONDecoder().decode(LibraryContents.self, from: JSONEncoder().encode(contents))
        XCTAssertEqual(restored, contents)
        XCTAssertEqual(restored.releases[0].artistInputs, inputs)
        XCTAssertEqual(restored.singleTracks[0].artistInputs, inputs)
        let item = QueueItem(feedGuid: "r", trackGuid: "different", title: "Track", artist: "Track artist",
                             audioURL: URL(string: "https://example.org/t")!)
        let track = try XCTUnwrap(LibraryTrack(item: item.feedPageItem, release: FeedPageRelease(
            feedGuid: "r", title: "Release", releaseDate: nil, imageUrl: nil, releaseKind: nil,
            trackCount: 0, typeWord: nil, releaseArtist: "Release artist", releaseArtistSource: "itunes_author",
            publishers: inputs.publishers.compactMap(\.releaseLink))))
        XCTAssertEqual(track.artist, "Track artist")
        XCTAssertEqual(track.artistInputs?.releaseArtist, "Release artist")
    }
}

/// Operator choice, 2026-12-07: the Library computes each type word again when it loads.
extension LibraryStoreTests {
    func testStoredReleaseWordBecomesSingleOnLoadAndIsSaved() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("library.json")
        // A file from before 2026-12-07: no kind, no count, and the word "Release" for a feed with no stated kind.
        let json = #"{"releases":[{"feedGuid":"r","title":"R","artist":"A","typeWord":"Release","tracks":[{"feedGuid":"r","trackGuid":"t","title":"T","artist":"A","releaseTitle":"R","typeWord":"Release","audioURL":"https://example.org/t"}]},{"feedGuid":"e","title":"E","artist":"A","typeWord":"EP","tracks":[]}],"singleTracks":[{"feedGuid":"s","trackGuid":"u","title":"U","artist":"A","releaseTitle":"S","typeWord":"Release","audioURL":"https://example.org/u"}]}"#
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(json.utf8).write(to: url)
        let contents = LibraryStore(fileURL: url).read()
        XCTAssertEqual(contents.releases[0].typeWord, "Single")
        XCTAssertEqual(contents.releases[0].tracks[0].typeWord, "Single")
        XCTAssertEqual(contents.releases[1].typeWord, "EP")
        XCTAssertEqual(contents.singleTracks[0].typeWord, "")
        let saved = try JSONDecoder().decode(LibraryContents.self, from: Data(contentsOf: url))
        XCTAssertEqual(saved, contents)
    }

    func testStoredKindAndCountGiveTheWordAgain() {
        var stored = LibraryRelease(
            feedGuid: "r", title: "R", artist: "A", typeWord: "Release", tracks: [track("a")], trackCount: 2
        )
        XCTAssertEqual(LibraryContents(releases: [stored]).withTypeWordsAgain().releases[0].typeWord, "Album")
        stored.releaseKind = "single"
        XCTAssertEqual(LibraryContents(releases: [stored]).withTypeWordsAgain().releases[0].typeWord, "Single")
    }
}
