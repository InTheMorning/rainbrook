import Foundation
import XCTest
@testable import RainbrookCore

final class PersonalPlaylistsTests: XCTestCase {
    func testTrackCodingKeepsLargeInteger() throws {
        var item = track("Large")
        item.durationSeconds = 9_007_199_254_740_993
        let bytes = try JSONEncoder().encode(item)
        let decoded = try JSONDecoder().decode(LibraryTrack.self, from: bytes)
        XCTAssertEqual(decoded.durationSeconds, 9_007_199_254_740_993)
    }

    private let now = Date(timeIntervalSince1970: 100)

    private func track(_ title: String) -> LibraryTrack {
        LibraryTrack(
            feedGuid: "release", trackGuid: title, title: title, artist: "Artist",
            releaseTitle: "Release", typeWord: "Track", releaseDate: now,
            durationSeconds: 123, artworkURL: URL(string: "https://example.org/art.jpg"),
            audioURL: URL(string: "https://example.org/\(title).mp3")!
        )
    }

    func testCreateTrimsNameAndKeepsTracksAndDate() throws {
        var playlists = PersonalPlaylists()
        let tracks = [track("A"), track("B")]
        let id = try XCTUnwrap(playlists.create(name: "  Night  ", tracks: tracks, now: now))
        let playlist = try XCTUnwrap(playlists.playlist(id: id))
        XCTAssertEqual(playlist.id, id)
        XCTAssertEqual(playlist.name, "Night")
        XCTAssertEqual(playlist.created, now)
        XCTAssertEqual(playlist.entries.map(\.track), tracks)
        let before = playlists
        for name in ["", "   ", "\t\n"] {
            XCTAssertNil(playlists.create(name: name, tracks: tracks, now: now))
        }
        XCTAssertEqual(playlists, before)
        let emptyID = try XCTUnwrap(playlists.create(name: "Empty", tracks: [], now: now))
        XCTAssertEqual(playlists.playlist(id: emptyID)?.entries, [])
    }

    func testAddKeepsDuplicateTracksWithDistinctEntryIDs() throws {
        var playlists = PersonalPlaylists()
        let first = track("A")
        let id = try XCTUnwrap(playlists.create(name: "Night", tracks: [first], now: now))
        let original = try XCTUnwrap(playlists.playlist(id: id)?.entries.first)
        playlists.add([first, track("B")], to: id)
        let entries = try XCTUnwrap(playlists.playlist(id: id)?.entries)
        XCTAssertEqual(entries.map(\.track), [first, first, track("B")])
        XCTAssertEqual(entries.first, original)
        XCTAssertEqual(Set(entries.map(\.id)).count, 3)
        let before = playlists
        playlists.add([], to: id)
        XCTAssertEqual(playlists, before)
    }

    func testMoveRemoveAndDeleteKeepOtherEntriesAndPlaylists() throws {
        var playlists = PersonalPlaylists()
        let id = try XCTUnwrap(playlists.create(name: "Night", tracks: [track("A"), track("B"), track("C")], now: now))
        let otherID = try XCTUnwrap(playlists.create(name: "Other", tracks: [track("A")], now: now))
        let other = playlists.playlist(id: otherID)
        let original = try XCTUnwrap(playlists.playlist(id: id)?.entries)
        playlists.move(in: id, from: IndexSet(integer: 0), to: 3)
        XCTAssertEqual(playlists.playlist(id: id)?.entries, [original[1], original[2], original[0]])
        playlists.remove(entryIDs: [original[2].id, UUID()], from: id)
        XCTAssertEqual(playlists.playlist(id: id)?.entries, [original[1], original[0]])
        playlists.delete(id: id)
        XCTAssertNil(playlists.playlist(id: id))
        XCTAssertEqual(playlists.playlists, [try XCTUnwrap(other)])
    }

    func testRemoveUsesEntryIDsForDuplicateTracks() throws {
        var playlists = PersonalPlaylists()
        let id = try XCTUnwrap(playlists.create(name: "Night", tracks: [track("A"), track("A")], now: now))
        let entries = try XCTUnwrap(playlists.playlist(id: id)?.entries)
        playlists.remove(entryIDs: [entries[0].id], from: id)
        XCTAssertEqual(playlists.playlist(id: id)?.entries, [entries[1]])
    }

    func testUnknownPlaylistIDsChangeNothing() throws {
        var playlists = PersonalPlaylists()
        let id = try XCTUnwrap(playlists.create(name: "Night", tracks: [track("A")], now: now))
        let entryID = try XCTUnwrap(playlists.playlist(id: id)?.entries.first?.id)
        let before = playlists
        let unknown = UUID()
        XCTAssertNil(playlists.playlist(id: unknown))
        playlists.add([track("B")], to: unknown)
        playlists.move(in: unknown, from: IndexSet(integer: 0), to: 1)
        playlists.remove(entryIDs: [entryID], from: unknown)
        playlists.delete(id: unknown)
        XCTAssertEqual(playlists, before)
    }

    func testMoveMultipleEntriesAndInvalidOffsets() throws {
        var playlists = PersonalPlaylists()
        let id = try XCTUnwrap(playlists.create(
            name: "Night", tracks: ["A", "B", "C", "D"].map(track), now: now
        ))
        let entries = try XCTUnwrap(playlists.playlist(id: id)?.entries)
        playlists.move(in: id, from: IndexSet([1, 3]), to: 0)
        XCTAssertEqual(playlists.playlist(id: id)?.entries, [entries[1], entries[3], entries[0], entries[2]])
        playlists.move(in: id, from: IndexSet(integer: 0), to: 100)
        XCTAssertEqual(playlists.playlist(id: id)?.entries, [entries[3], entries[0], entries[2], entries[1]])
        playlists.move(in: id, from: IndexSet(integer: 3), to: -1)
        XCTAssertEqual(playlists.playlist(id: id)?.entries, [entries[1], entries[3], entries[0], entries[2]])
        let before = playlists
        playlists.move(in: id, from: [], to: 0)
        playlists.move(in: id, from: IndexSet(integer: 99), to: 0)
        XCTAssertEqual(playlists, before)
    }

    func testStoreReadsMissingInvalidAndValidFiles() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("Rainbrook/playlists.json")
        let store = PersonalPlaylistStore(fileURL: url, empty: PersonalPlaylists())
        XCTAssertEqual(store.read(), PersonalPlaylists())
        var playlists = PersonalPlaylists()
        let id = try XCTUnwrap(playlists.create(name: "Night", tracks: [track("A"), track("A")], now: now))
        playlists.add([track("B")], to: id)
        try store.write(playlists)
        XCTAssertEqual(store.read(), playlists)
        for text in ["bad JSON", "{}"] {
            try Data(text.utf8).write(to: url)
            XCTAssertEqual(store.read(), PersonalPlaylists())
        }
    }

    func testPersonalRowsUseCreationDateAndNaturalNameOrder() {
        var playlists = PersonalPlaylists()
        _ = playlists.create(name: "Mix 10", tracks: [], now: now)
        _ = playlists.create(name: "Mix 2", tracks: [], now: now.addingTimeInterval(10))
        XCTAssertEqual(personalPlaylistRows(playlists, sort: .newest).map(\.name), ["Mix 2", "Mix 10"])
        XCTAssertEqual(personalPlaylistRows(playlists, sort: .oldest).map(\.name), ["Mix 10", "Mix 2"])
        XCTAssertEqual(personalPlaylistRows(playlists, sort: .aToZ).map(\.name), ["Mix 2", "Mix 10"])
        XCTAssertEqual(personalPlaylistRows(playlists, sort: .zToA).map(\.name), ["Mix 10", "Mix 2"])
    }

    func testPersonalPlaylistRouteHasNoFollow() {
        let id = UUID()
        let route = BrowserRoute.personalPlaylist(id: id, name: "Night")
        XCTAssertNil(route.follow)
        XCTAssertEqual(route, .personalPlaylist(id: id, name: "Night"))
        XCTAssertNotEqual(route, .personalPlaylist(id: UUID(), name: "Night"))
    }
}
