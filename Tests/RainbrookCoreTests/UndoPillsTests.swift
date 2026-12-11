import Foundation
import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class UndoPillsTests: XCTestCase {
    private var removal: Removal { Removal(item: .track, title: "Night Drive", count: 1) }
    private var data: ActionMessage.Undo { .library(before: libraryFixture(), downloads: ["t"]) }

    func testRemovalAnnouncesOnceAndResumesAfterShortPill() throws {
        var pills = UndoPills()
        let effects = pills.removed(removal, undo: data, time: .usual, nowMs: 100)
        let text = try XCTUnwrap(pills.view.pill?.text)
        XCTAssertEqual(effects, [.announce(text), .schedule(atMs: 10_100)])
        let number = pills.view.pill?.number
        XCTAssertEqual(pills.addedToUpNext(place: .next, tracks: 1, nowMs: 1_100),
                       [.announce("Plays next"), .schedule(atMs: 4_100)])
        XCTAssertNil(pills.view.pill?.undo)
        XCTAssertEqual(pills.clock(nowMs: 4_100), [.schedule(atMs: 13_100)])
        XCTAssertEqual(pills.view.pill?.number, number)
    }

    func testSecondRemovalDiscardsFirstAndForgetsItsData() {
        var pills = UndoPills()
        let first = data
        _ = pills.removed(removal, undo: first, time: .usual, nowMs: 0)
        let second = ActionMessage.Undo.download(trackGuids: ["second"])
        let effects = pills.removed(removal, undo: second, time: .usual, nowMs: 1)
        XCTAssertEqual(effects.first, .discard(first))
        XCTAssertEqual(pills.undo(number: 1), [])
        XCTAssertEqual(pills.background(), [.discard(second)])
        XCTAssertEqual(pills.undo(number: 2), [])
    }

    func testUndoAfterPillLeavesOperatesOnlyOnce() {
        var pills = UndoPills()
        _ = pills.removed(removal, undo: data, time: .usual, nowMs: 0)
        XCTAssertEqual(pills.clock(nowMs: 10_000), [])
        XCTAssertNil(pills.view.pill)
        XCTAssertEqual(pills.view.undo, 1)
        XCTAssertEqual(pills.undo(number: 1), [.putBack(data)])
        XCTAssertEqual(pills.undo(number: 1), [])
        XCTAssertEqual(pills.background(), [])
    }

    func testBackgroundDiscardsDownloadOnlyWhenUndoEnds() {
        var pills = UndoPills()
        let download = ActionMessage.Undo.download(trackGuids: ["t"])
        _ = pills.removed(removal, undo: download, time: .usual, nowMs: 0)
        XCTAssertEqual(pills.clock(nowMs: 10_000), [])
        let effects = pills.background()
        XCTAssertEqual(effects, [.discard(download)])
        guard case .discard(let data) = effects.first else { return XCTFail("Missing discard") }
        XCTAssertEqual(data.downloadGuids, ["t"])
        XCTAssertEqual(pills.background(), [])
        _ = pills.removed(removal, undo: download, time: .usual, nowMs: 0)
        let restored = pills.undo(number: 2)
        XCTAssertEqual(restored, [.putBack(download)])
        XCTAssertFalse(restored.contains { if case .discard = $0 { true } else { false } })
    }

    func testShortPillHasNoUndoAndEndsAfterThreeSeconds() {
        var pills = UndoPills()
        XCTAssertEqual(pills.addedToUpNext(place: .end, tracks: 3, nowMs: 7),
                       [.announce("Added 3 tracks to Up Next"), .schedule(atMs: 3_007)])
        XCTAssertNil(pills.view.undo)
        XCTAssertNil(pills.view.pill?.undo)
        XCTAssertEqual(pills.clock(nowMs: 3_006), [])
        XCTAssertNotNil(pills.view.pill)
        XCTAssertEqual(pills.clock(nowMs: 3_007), [])
        XCTAssertNil(pills.view.pill)
    }

    func testVoiceOverPillEndsAtActionAndUndoStays() {
        var pills = UndoPills()
        XCTAssertEqual(pills.removed(removal, undo: data, time: .untilNextAction, nowMs: 0),
                       [.announce("Removed \"Night Drive\"")])
        XCTAssertNil(pills.view.pill?.endsAtMs)
        XCTAssertEqual(pills.action(), [])
        XCTAssertNil(pills.view.pill)
        XCTAssertEqual(pills.undo(number: 1), [.putBack(data)])
    }

    func testLibraryRestorationKeepsLaterAdditionsAndCurrentItems() throws {
        func track(_ guid: String, title: String = "Track") -> LibraryTrack {
            LibraryTrack(feedGuid: guid, trackGuid: guid, title: title, artist: "Artist",
                         releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/track")!)
        }
        let removed = track("removed")
        let added = track("added")
        let original = LibraryRelease(feedGuid: "existing", title: "Original", artist: "Artist", typeWord: "Album", tracks: [])
        let updated = LibraryRelease(feedGuid: "existing", title: "Updated", artist: "Artist", typeWord: "Album", tracks: [])
        let release = LibraryRelease(feedGuid: "removed-release", title: "Removed", artist: "Artist", typeWord: "Album", tracks: [])
        let later = LibraryRelease(feedGuid: "later", title: "Later", artist: "Artist", typeWord: "Album", tracks: [])
        let before = libraryFixture(releases: [original, release], singleTracks: [removed, track("shared")])
        let model = MusicIndexFFI.LibraryModel()
        for event in [LibraryEvent.addRelease(release: updated), .addRelease(release: later),
                      .addTrack(track: added), .addTrack(track: track("shared", title: "Updated"))] {
            _ = try model.update(event: event)
        }
        let events = libraryRestorationEvents(before: before, current: model.view())
        XCTAssertEqual(events, [.addRelease(release: release), .addTrack(track: removed)])
        for event in events { _ = try model.update(event: event) }
        XCTAssertEqual(Set(model.view().releases.map(\.feedGuid)), ["existing", "removed-release", "later"])
        XCTAssertEqual(model.view().releases.first { $0.feedGuid == "existing" }?.title, "Updated")
        XCTAssertEqual(Set(model.view().singleTracks.map(\.trackGuid)), ["removed", "added", "shared"])
        XCTAssertEqual(model.view().singleTracks.first { $0.trackGuid == "shared" }?.title, "Updated")
        XCTAssertEqual(libraryRestorationEvents(before: before, current: model.view()), [])
    }

    func testPlaylistRestorationKeepsLaterPlaylistsAndEntries() throws {
        let track = LibraryTrack(feedGuid: "f", trackGuid: "t", title: "Track", artist: "Artist",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        var current = PersonalPlaylists()
        let deleted = try XCTUnwrap(current.create(name: "Deleted", tracks: [track], now: .distantPast))
        let kept = try XCTUnwrap(current.create(name: "Kept", tracks: [track, track, track], now: .distantPast))
        let before = current
        let entries = try XCTUnwrap(before.playlist(id: kept)).entries
        current.delete(id: deleted)
        current.remove(entryIDs: [entries[0].id, entries[2].id], from: kept)
        current.add([track], to: kept)
        let laterEntry = try XCTUnwrap(current.playlist(id: kept)?.entries.last)
        let later = try XCTUnwrap(current.create(name: "Later", tracks: [track], now: .distantFuture))
        let restored = current.restoring(before)
        XCTAssertEqual(restored.playlists.map(\.id), [deleted, kept, later])
        XCTAssertEqual(restored.playlist(id: deleted), before.playlist(id: deleted))
        XCTAssertEqual(restored.playlist(id: kept)?.entries, entries + [laterEntry])
        XCTAssertEqual(restored.playlist(id: later), current.playlist(id: later))
        XCTAssertEqual(restored.restoring(before), restored)
    }

    func testFailedRestorationCanRegisterTheSameRemovalAgain() throws {
        var pills = UndoPills()
        _ = pills.removed(removal, undo: data, time: .usual, nowMs: 0)
        let number = try XCTUnwrap(pills.view.undo)
        let savedRemoval = try XCTUnwrap(pills.removal(number: number))
        XCTAssertEqual(pills.undo(number: number), [.putBack(data)])
        XCTAssertNil(pills.removal(number: number))
        _ = pills.removed(savedRemoval, undo: data, time: .usual, nowMs: 100)
        let retry = try XCTUnwrap(pills.view.undo)
        XCTAssertNotEqual(retry, number)
        XCTAssertEqual(pills.view.pill?.text, "Removed \"Night Drive\"")
        XCTAssertEqual(pills.undo(number: retry), [.putBack(data)])
    }

    func testAppHasNoRemovedRowMessages() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("Rainbrook")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
        for case let file as URL in files where file.pathExtension == "swift" {
            let source = try String(contentsOf: file, encoding: .utf8)
            for old in ["ActionRows", "ActionMessageRow", "StationListRow.deleted"] {
                XCTAssertFalse(source.contains(old), "\(file.lastPathComponent) uses \(old)")
            }
        }
    }
    func testPlaylistUndoKeepsStateAndOptionalReopenID() throws {
        let track = LibraryTrack(feedGuid: "f", trackGuid: "t", title: "T", artist: "A",
                                 releaseTitle: "R", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        var playlists = PersonalPlaylists()
        let id = try XCTUnwrap(playlists.create(name: "Night", tracks: [track, track], now: Date(timeIntervalSince1970: 100)))
        let before = playlists
        for reopen in [nil, id] as [UUID?] {
            let data = ActionMessage.Undo.playlists(before: before, reopen: reopen)
            playlists.delete(id: id)
            guard case .playlists(let restored, let pageID) = data else { return XCTFail("Missing playlists") }
            XCTAssertEqual(restored, before)
            XCTAssertEqual(pageID, reopen)
            XCTAssertNotEqual(playlists, restored)
            playlists = restored
        }
    }

    func testLibraryUndoKeepsReleaseAndSingleTracks() throws {
        let track = LibraryTrack(feedGuid: "f", trackGuid: "t", title: "T", artist: "A",
                                 releaseTitle: "R", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        let release = LibraryRelease(feedGuid: "f", title: "R", artist: "A", typeWord: "Album", tracks: [track])
        let before = libraryFixture(releases: [release], singleTracks: [track])
        let changed = libraryFixture()
        let data = ActionMessage.Undo.library(before: before, downloads: [])
        guard case .library(let restored, _) = data else { return XCTFail("Missing Library contents") }
        XCTAssertNotEqual(changed, restored)
        XCTAssertEqual(restored, before)
    }
}
