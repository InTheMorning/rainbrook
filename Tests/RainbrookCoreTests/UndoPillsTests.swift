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
        XCTAssertEqual(pills.undo(number: 1, nowMs: 20_000), [])
        XCTAssertEqual(pills.background(), [.discard(second)])
        XCTAssertEqual(pills.undo(number: 2, nowMs: 20_000), [])
    }

    func testUndoAfterPillLeavesOperatesOnlyOnce() {
        var pills = UndoPills()
        _ = pills.removed(removal, undo: data, time: .usual, nowMs: 0)
        XCTAssertEqual(pills.clock(nowMs: 10_000), [])
        XCTAssertNil(pills.view.pill)
        XCTAssertEqual(pills.view.undo, 1)
        XCTAssertEqual(pills.undo(number: 1, nowMs: 20_000), [.putBack(data)])
        XCTAssertEqual(pills.undo(number: 1, nowMs: 20_000), [])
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
        let restored = pills.undo(number: 2, nowMs: 20_000)
        XCTAssertEqual(restored, [.putBack(download)])
        XCTAssertFalse(restored.contains { if case .discard = $0 { true } else { false } })
    }

    func testRemoveAllDownloadsAnnouncesTheUndoButton() {
        var pills = UndoPills()
        let removal = Removal(item: .allDownloads, title: "Track", count: 1)
        let undo = ActionMessage.Undo.download(trackGuids: ["track"])
        XCTAssertEqual(pills.removed(removal, undo: undo, time: .usual, nowMs: 0),
                       [.announce("Undo remove all"), .schedule(atMs: 10_000)])
        XCTAssertEqual(pills.view.pill?.text, "")
        XCTAssertEqual(pills.view.pill?.undoWord, "Undo remove all")
        XCTAssertEqual(pills.undo(number: 1, nowMs: 20_000), [.putBack(undo)])
    }

    func testShortPillHasNoUndoAndEndsAfterThreeSeconds() {
        var pills = UndoPills()
        XCTAssertEqual(pills.addedToUpNext(place: .end, tracks: 3, nowMs: 7),
                       [.announce("Added 3 tracks to Queue"), .schedule(atMs: 3_007)])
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
        XCTAssertEqual(pills.undo(number: 1, nowMs: 20_000), [.putBack(data)])
    }

    func testBellUndoRestoresTheBellOnceAndKeepsTheRemoval() throws {
        var pills = UndoPills()
        let removalUndo = data
        _ = pills.removed(removal, undo: removalUndo, time: .usual, nowMs: 0)
        let effects = pills.bellOn(feedGuid: "feed", title: "Cedar Signal", group: .music, time: .usual, nowMs: 100)
        XCTAssertEqual(effects, [.announce("Notifications on for Cedar Signal"), .schedule(atMs: 10_100)])
        let bell = try XCTUnwrap(pills.view.pill?.undo)
        XCTAssertEqual(pills.view.undo, 1)
        XCTAssertNil(pills.removal(number: bell))
        XCTAssertEqual(pills.undo(number: bell, nowMs: 200).first, .putBack(.bell(feedGuid: "feed", group: .music, title: "Cedar Signal")))
        XCTAssertEqual(pills.undo(number: bell, nowMs: 300), [])
        XCTAssertEqual(pills.undo(number: 1, nowMs: 300), [.putBack(removalUndo)])
    }

    func testBellUndoEndsWithItsPill() throws {
        let replacements: [(inout UndoPills) -> [UndoEffect]] = [
            { $0.bellOn(feedGuid: "other", title: "Other", group: .music, time: .usual, nowMs: 100) },
            { $0.removed(self.removal, undo: self.data, time: .usual, nowMs: 100) },
            { $0.addedToUpNext(place: .next, tracks: 1, nowMs: 100) },
            { $0.clock(nowMs: 10_000) },
            { $0.background() }
        ]
        for replace in replacements {
            var pills = UndoPills()
            _ = pills.bellOn(feedGuid: "feed", title: "Cedar Signal", group: .music, time: .usual, nowMs: 0)
            let bell = try XCTUnwrap(pills.view.pill?.undo)
            XCTAssertFalse(replace(&pills).contains { if case .discard = $0 { true } else { false } })
            XCTAssertEqual(pills.undo(number: bell, nowMs: 11_000), [])
        }

        var pills = UndoPills()
        _ = pills.bellOn(feedGuid: "feed", title: "Cedar Signal", group: .music, time: .untilNextAction, nowMs: 0)
        let bell = try XCTUnwrap(pills.view.pill?.undo)
        XCTAssertNil(pills.view.pill?.endsAtMs)
        XCTAssertEqual(pills.action(), [])
        XCTAssertEqual(pills.undo(number: bell, nowMs: 100), [])
    }

    func testLibraryRestorationKeepsLaterAdditionsAndCurrentItems() throws {
        func track(_ guid: String, title: String = "Track") -> LibraryTrack {
            LibraryTrack(group: .music, feedGuid: guid, trackGuid: guid, title: title, artist: "Artist",
                         releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/track")!)
        }
        let removed = track("removed")
        let added = track("added")
        let original = LibraryRelease(group: .music, feedGuid: "existing", title: "Original", artist: "Artist", typeWord: "Album", tracks: [])
        let updated = LibraryRelease(group: .music, feedGuid: "existing", title: "Updated", artist: "Artist", typeWord: "Album", tracks: [])
        let release = LibraryRelease(group: .music, feedGuid: "removed-release", title: "Removed", artist: "Artist", typeWord: "Album", tracks: [])
        let later = LibraryRelease(group: .music, feedGuid: "later", title: "Later", artist: "Artist", typeWord: "Album", tracks: [])
        let before = libraryFixture(releases: [original, release], singleTracks: [removed, track("shared")])
        let model = MusicIndexFFI.LibraryModel()
        for event in [LibraryEvent.addRelease(release: updated), .addRelease(release: later),
                      .addTrack(track: added), .addTrack(track: track("shared", title: "Updated"))] {
            _ = try model.update(event: event)
        }
        let events = libraryRestorationEvents(before: before, current: model.view(language: "en"))
        XCTAssertEqual(events, [.addRelease(release: release), .addTrack(track: removed)])
        for event in events { _ = try model.update(event: event) }
        XCTAssertEqual(Set(model.view(language: "en").releases.map(\.feedGuid)), ["existing", "removed-release", "later"])
        XCTAssertEqual(model.view(language: "en").releases.first { $0.feedGuid == "existing" }?.title, "Updated")
        XCTAssertEqual(Set(model.view(language: "en").singleTracks.map(\.trackGuid)), ["removed", "added", "shared"])
        XCTAssertEqual(model.view(language: "en").singleTracks.first { $0.trackGuid == "shared" }?.title, "Updated")
        XCTAssertEqual(libraryRestorationEvents(before: before, current: model.view(language: "en")), [])
    }

    func testFailedRestorationCanRegisterTheSameRemovalAgain() throws {
        var pills = UndoPills()
        _ = pills.removed(removal, undo: data, time: .usual, nowMs: 0)
        let number = try XCTUnwrap(pills.view.undo)
        let savedRemoval = try XCTUnwrap(pills.removal(number: number))
        XCTAssertEqual(pills.undo(number: number, nowMs: 20_000), [.putBack(data)])
        XCTAssertNil(pills.removal(number: number))
        _ = pills.removed(savedRemoval, undo: data, time: .usual, nowMs: 100)
        let retry = try XCTUnwrap(pills.view.undo)
        XCTAssertNotEqual(retry, number)
        XCTAssertEqual(pills.view.pill?.text, "Removed \"Night Drive\"")
        XCTAssertEqual(pills.undo(number: retry, nowMs: 20_000), [.putBack(data)])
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
    func testPlaylistUndoKeepsSnapshotAndOptionalReopenID() throws {
        let model = PlaylistsModel()
        _ = try model.update(event: .create(id: "night", name: "Night", entries: [], nowMs: 100_000))
        let before = model.snapshot()
        for reopen in [nil, "night"] as [String?] {
            let data = ActionMessage.Undo.playlists(before: before, reopen: reopen)
            var pills = UndoPills()
            _ = pills.removed(removal, undo: data, time: .usual, nowMs: 0)
            _ = try model.update(event: .delete(playlistId: "night"))
            let effects = pills.undo(number: 1, nowMs: 20_000)
            guard case .putBack(.playlists(let snapshot, let pageID)) = effects.first else {
                return XCTFail("Missing playlist snapshot")
            }
            XCTAssertEqual(snapshot, before)
            XCTAssertEqual(pageID, reopen)
            _ = model.restore(snapshot: snapshot)
            XCTAssertEqual(model.view().playlists.map(\.id), ["night"])
        }
    }

    func testLibraryUndoKeepsReleaseAndSingleTracks() throws {
        let track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "T", artist: "A",
                                 releaseTitle: "R", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        let release = LibraryRelease(group: .music, feedGuid: "f", title: "R", artist: "A", typeWord: "Album", tracks: [track])
        let before = libraryFixture(releases: [release], singleTracks: [track])
        let changed = libraryFixture()
        let data = ActionMessage.Undo.library(before: before, downloads: [])
        guard case .library(let restored, _) = data else { return XCTFail("Missing Library contents") }
        XCTAssertNotEqual(changed, restored)
        XCTAssertEqual(restored, before)
    }
}
