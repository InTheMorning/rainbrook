import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class PlaylistMigrationFixtureTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Vectors/playlists"))
        return try Data(contentsOf: url)
    }

    private func json(_ data: Data) throws -> NSDictionary {
        try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    func testSwiftPlaylistFileKeepsItsStoredValues() throws {
        let bytes = try fixture("playlists")
        let model = PlaylistsModel()
        _ = try model.update(event: .load(json: bytes))
        let lists = model.view().playlists
        XCTAssertEqual(lists.map(\.name), ["Night", "Morning"])
        XCTAssertEqual(lists.map(\.created), [100, 160])
        XCTAssertEqual(lists.map { $0.entries.count }, [3, 0])
        XCTAssertEqual(lists[0].entries.map(\.track.trackGuid), ["A", "B", "C"])
        let snapshot = model.snapshot()
        _ = try model.update(event: .delete(playlistId: lists[0].id))
        let effects = model.restore(snapshot: snapshot)
        guard case .savePlaylists(let saved) = effects.first else { return XCTFail("Missing saved playlists") }
        XCTAssertEqual(try json(saved), addingStoredCandidates(try json(bytes)) as? NSDictionary)
        let stored = try XCTUnwrap(try json(saved)["playlists"] as? [[String: Any]])
        XCTAssertEqual(stored[0]["created"] as? Double, -978_307_100)
        XCTAssertEqual(stored[1]["created"] as? Double, -978_307_039.875)
    }

    func testSwiftPrivateLibraryFileKeepsItsSourceAndValueBlocks() throws {
        let bytes = try fixture("library")
        let model = MusicIndexFFI.LibraryModel()
        _ = try model.update(event: .load(library: bytes, follows: nil))
        let release = try XCTUnwrap(model.view(language: "en").releases.first)
        XCTAssertEqual(release.title, "Private Album")
        guard case .privateFeed(let storedSource) = release.librarySource else {
            return XCTFail("Missing stored feed URL")
        }
        XCTAssertEqual(storedSource.url, model.view(language: "en").privateFeeds.first?.source.url)
        guard case .privateFeed(let trackSource) = release.tracks.first?.librarySource else {
            return XCTFail("Missing stored track feed URL")
        }
        XCTAssertEqual(trackSource.url, storedSource.url)
        XCTAssertEqual(model.view(language: "en").privateFeeds.first?.source.url, "https://example.com/private/music.xml?token=secret")
        XCTAssertEqual(model.view(language: "en").privateFeeds.first?.source.etag, "example-tag")
        XCTAssertEqual(model.view(language: "en").privateFeeds.first?.source.lastFetch, -978_307_100)
        let blocks = try XCTUnwrap(release.valueBlocks)
        let values = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(blocks.utf8)) as? [[String: Any]])
        XCTAssertEqual(values.first?["valueType"] as? String, "lightning")
        let recipients = try XCTUnwrap(values.first?["recipients"] as? [[String: Any]])
        XCTAssertEqual(recipients.map { $0["split"] as? String }, ["90", "10"])
        XCTAssertEqual(recipients.map { $0["fee"] as? Bool }, [false, true])
        XCTAssertEqual(release.tracks.map(\.channelValueBlocks), [blocks, blocks])
        XCTAssertEqual(release.tracks.map(\.valueBlocks), ["[]", "[]"])
        _ = try model.update(event: .removeRelease(feedGuid: release.feedGuid))
        let effects = try model.update(event: .addRelease(release: release))
        guard case .saveLibrary(let saved) = effects.first else { return XCTFail("Missing saved Library") }
        XCTAssertEqual(try json(saved), addingStoredCandidates(try json(bytes)) as? NSDictionary)
    }
}
