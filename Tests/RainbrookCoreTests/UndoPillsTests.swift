import Foundation
import XCTest
import MusicIndexFFI
@testable import RainbrookCore

final class UndoPillsTests: XCTestCase {
    private var removal: Removal { Removal(item: .track, title: "Night Drive", count: 1) }
    private var data: ActionMessage.Undo { .library(before: libraryFixture(), removedTracks: ["t"], downloads: ["t"]) }

    func testRemovalAnnouncesOnceAndResumesAfterShortPill() throws {
        var pills = UndoPills()
        let effects = pills.removed(removal, undo: data, time: .usual, nowMs: 100)
        let text = try XCTUnwrap(pills.view.pill?.text)
        XCTAssertEqual(effects, [.announce(text), .schedule(atMs: 10_100)])
        let number = pills.view.pill?.number
        XCTAssertEqual(addToQueue(["a"], place: .next, in: &pills, nowMs: 1_100),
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
        XCTAssertEqual(addToQueue(["a"], place: .end, in: &pills, nowMs: 7),
                       [.announce("Added to Queue"), .schedule(atMs: 3_007)])
        XCTAssertNil(pills.view.undo)
        XCTAssertNil(pills.view.pill?.undo)
        XCTAssertEqual(pills.clock(nowMs: 3_006), [])
        XCTAssertNotNil(pills.view.pill)
        XCTAssertEqual(pills.clock(nowMs: 3_007), [])
        XCTAssertNil(pills.view.pill)
    }

    /// musicindex ADR 0174 R-NOTICE-8
    func testNoticeShowsItsTextOneTimeAndKeepsTheUndoOfARemoval() throws {
        var pills = UndoPills()
        _ = pills.removed(removal, undo: data, time: .usual, nowMs: 0)
        let removed = try XCTUnwrap(pills.view.pill)
        XCTAssertEqual(pills.notice("Play a track first.", time: .usual, nowMs: 1_000),
                       [.announce("Play a track first."), .schedule(atMs: 4_000)])
        XCTAssertEqual(pills.view.pill?.text, "Play a track first.")
        XCTAssertNil(pills.view.pill?.undo)
        XCTAssertEqual(pills.notice("Play a track first.", time: .usual, nowMs: 2_000), [])
        XCTAssertEqual(pills.view.pill?.endsAtMs, 4_000)
        _ = pills.clock(nowMs: 4_000)
        XCTAssertEqual(pills.view.pill?.text, removed.text)
        XCTAssertEqual(pills.undo(number: 1, nowMs: 5_000), [.putBack(data)])

        XCTAssertEqual(pills.notice("Play a track first.", time: .usual, nowMs: 6_000).count, 2)
        XCTAssertEqual(pills.notice("Your history is empty.", time: .usual, nowMs: 6_500).first,
                       .announce("Your history is empty."))
        XCTAssertEqual(pills.view.pill?.text, "Your history is empty.")
        _ = pills.clock(nowMs: 9_500)
        XCTAssertNil(pills.view.pill)
        _ = addToQueue(["a"], place: .next, in: &pills, nowMs: 10_000)
        XCTAssertEqual(pills.view.pill?.text, "Plays next")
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

    func testAdditionUndoOperatesOnceAndKeepsTheRemoval() throws {
        var pills = UndoPills()
        let removalUndo = data
        _ = pills.removed(removal, undo: removalUndo, time: .usual, nowMs: 0)
        let number = pills.nextNumber()
        let effects = pills.added(Addition(to: .downloads, selected: 12, added: 12), number: number,
                                  undo: .addition(number: number), time: .usual, nowMs: 100)
        XCTAssertEqual(effects, [.announce("Added 12 tracks to downloads"), .schedule(atMs: 10_100)])
        XCTAssertEqual(pills.view.undo, number)
        XCTAssertNil(pills.removal(number: number))
        XCTAssertEqual(pills.undo(number: number, nowMs: 200).first, .putBack(.addition(number: number)))
        XCTAssertEqual(pills.undo(number: number, nowMs: 300), [])
        XCTAssertEqual(pills.view.undo, 1)
        XCTAssertEqual(pills.undo(number: 1, nowMs: 300), [.putBack(removalUndo)])
    }

    func testAdditionUndoEndsWithItsPillAndDiscardsNothing() {
        let replacements: [(inout UndoPills) -> [UndoEffect]] = [
            { $0.added(Addition(to: .downloads, selected: 2, added: 2), number: $0.nextNumber(),
                       undo: .addition(number: 2), time: .usual, nowMs: 100) },
            { $0.removed(self.removal, undo: self.data, time: .usual, nowMs: 100) },
            { self.addToQueue(["later"], place: .next, in: &$0, nowMs: 100) },
            { $0.clock(nowMs: 10_000) },
            { $0.background() }
        ]
        for replace in replacements {
            var pills = UndoPills()
            _ = addToQueue(["a", "b"], place: .end, in: &pills, nowMs: 0)
            XCTAssertEqual(pills.view.pill?.undo, 1)
            XCTAssertFalse(replace(&pills).contains { if case .discard = $0 { true } else { false } })
            XCTAssertEqual(pills.undo(number: 1, nowMs: 11_000), [])
        }
    }

    /// A node change makes a new Library model, which has no batch record.
    func testAReplacedLibraryEndsTheAdditionPillAndKeepsTheItems() {
        var pills = UndoPills()
        _ = pills.removed(removal, undo: data, time: .usual, nowMs: 0)
        let number = pills.nextNumber()
        let undo = ActionMessage.Undo.addition(number: number)
        _ = pills.added(Addition(to: .libraryTracks, selected: 3, added: 3), number: number, undo: undo,
                        time: .usual, nowMs: 4_000)
        // The pill of the removal comes back for its last 6 seconds, and nothing is put back or discarded.
        XCTAssertEqual(pills.libraryReplaced(nowMs: 5_000), [.schedule(atMs: 11_000)])
        XCTAssertEqual(pills.view.pill?.text, "Removed \"Night Drive\"")
        XCTAssertEqual(pills.undo(number: number, nowMs: 5_100), [])
        XCTAssertEqual(pills.undo(number: 1, nowMs: 5_200), [.putBack(data)])
    }

    /// The record of Mark as Heard is only in the memory of the Library model that a node change replaces.
    func testAReplacedLibraryEndsTheUndoOfMarkAsHeard() throws {
        let row = "curator:list"
        let follows = Data(#"{"follows":[],"newItems":{"curators":[{"playlistGuid":"list","title":"List","curatorKey":"key","curatorName":"Name","foundAt":1}]}}"#.utf8)
        func marked() throws -> (model: MusicIndexFFI.LibraryModel, saved: Data) {
            let model = MusicIndexFFI.LibraryModel()
            _ = try model.update(event: .load(library: nil, follows: follows))
            let effects = try model.update(event: .markHeard(rowId: row))
            return (model, try XCTUnwrap(effects.compactMap { if case .saveFollows(let json) = $0 { json } else { nil } }.first))
        }
        XCTAssertFalse(try marked().model.update(event: .undoMarkHeard(rowId: row)).isEmpty)
        let replaced = MusicIndexFFI.LibraryModel()
        _ = try replaced.update(event: .load(library: nil, follows: try marked().saved))
        XCTAssertEqual(try replaced.update(event: .undoMarkHeard(rowId: row)).count, 0)

        let heard = Removal(item: .heard, title: "List", count: 1)
        for time in [UndoPillTime.usual, .untilNextAction] {
            var pills = UndoPills()
            _ = pills.removed(heard, undo: .heard(rowId: row), time: time, nowMs: 0)
            XCTAssertEqual(pills.libraryReplaced(nowMs: 1), [])
            XCTAssertNil(pills.view.pill)
            XCTAssertNil(pills.view.undo)
        }
        // The shake undo stays after the pill leaves, so it must end also.
        var hidden = UndoPills()
        _ = hidden.removed(heard, undo: .heard(rowId: row), time: .usual, nowMs: 0)
        _ = hidden.clock(nowMs: 10_000)
        XCTAssertEqual(hidden.view.undo, 1)
        XCTAssertEqual(hidden.libraryReplaced(nowMs: 10_001), [])
        XCTAssertNil(hidden.view.undo)
        // A pill that covers it stays, and the covered pill does not come back.
        var covered = UndoPills()
        _ = covered.removed(heard, undo: .heard(rowId: row), time: .usual, nowMs: 0)
        _ = addToQueue(["a", "b"], place: .end, in: &covered, nowMs: 100)
        XCTAssertEqual(covered.libraryReplaced(nowMs: 200), [])
        XCTAssertEqual(covered.view.undo, 2)
        XCTAssertEqual(covered.undo(number: 2, nowMs: 300), [.putBack(.addedToUpNext(ids: ["a", "b"]))])
        XCTAssertNil(covered.view.undo)
        // An addition to the Library covers it: the two undos end.
        var both = UndoPills()
        _ = both.removed(heard, undo: .heard(rowId: row), time: .usual, nowMs: 0)
        let number = both.nextNumber()
        _ = both.added(Addition(to: .libraryTracks, selected: 3, added: 3), number: number,
                       undo: .addition(number: number), time: .usual, nowMs: 100)
        XCTAssertEqual(both.libraryReplaced(nowMs: 200), [])
        XCTAssertNil(both.view.pill)
        XCTAssertNil(both.view.undo)
    }

    func testAReplacedLibraryKeepsEachPillThatNeedsNoLibraryRecord() {
        var downloads = UndoPills()
        let number = downloads.nextNumber()
        _ = downloads.added(Addition(to: .downloads, selected: 3, added: 3), number: number,
                            undo: .addition(number: number, changedLibrary: false), time: .usual, nowMs: 0)
        XCTAssertEqual(downloads.libraryReplaced(nowMs: 1), [])
        XCTAssertEqual(downloads.undo(number: number, nowMs: 2), [.putBack(.addition(number: number, changedLibrary: false))])
        var queue = UndoPills()
        _ = addToQueue(["a", "b"], place: .end, in: &queue, nowMs: 0)
        XCTAssertEqual(queue.libraryReplaced(nowMs: 1), [])
        XCTAssertEqual(queue.undo(number: 1, nowMs: 2), [.putBack(.addedToUpNext(ids: ["a", "b"]))])
        var removed = UndoPills()
        _ = removed.removed(removal, undo: data, time: .usual, nowMs: 0)
        XCTAssertEqual(removed.libraryReplaced(nowMs: 1), [])
        XCTAssertEqual(removed.undo(number: 1, nowMs: 2), [.putBack(data)])
    }

    /// The number of selected items decides if the pill shows, and the text gives the number of added items.
    func testSelectedItemsDecideThePillAndAddedItemsGiveItsText() {
        let cases: [(AddedTo, UInt32, UInt32, String?)] = [
            (.libraryTracks, 12, 1, "Added 1 track to Library"),
            (.playlist(title: "Night Drive"), 12, 12, "Added 12 tracks to \"Night Drive\""),
            (.downloads, 1, 1, nil), (.libraryReleases, 1, 1, nil), (.playlist(title: "Night Drive"), 1, 1, nil),
            (.downloads, 12, 0, nil)
        ]
        for (to, selected, added, text) in cases {
            var pills = UndoPills()
            let number = pills.nextNumber()
            _ = pills.added(Addition(to: to, selected: selected, added: added), number: number,
                            undo: .addition(number: number), time: .usual, nowMs: 0)
            XCTAssertEqual(pills.view.pill?.text, text)
            XCTAssertEqual(pills.undo(number: number, nowMs: 1), text == nil ? [] : [.putBack(.addition(number: number))])
        }
    }

    func testRandomAlbumArtworkBelongsToItsPill() throws {
        var pills = UndoPills()
        let cover = try XCTUnwrap(Cover("https://example.org/album.jpg", source: .index))
        let album = Addition(to: .upNextAlbum(title: "Low Tide"), selected: 1, added: 1)
        let first = pills.nextNumber()
        _ = pills.added(album, number: first, undo: .addedToUpNext(ids: ["first"]), artwork: .image(cover), time: .usual, nowMs: 0)
        XCTAssertEqual(pills.view.pill?.text, "Added \"Low Tide\" to Queue")
        XCTAssertEqual(pills.view.pill?.undo, first)
        XCTAssertEqual(pills.artwork(number: first), .image(cover))

        let second = pills.nextNumber()
        let undo = ActionMessage.Undo.addedToUpNext(ids: ["second"])
        _ = pills.added(album, number: second, undo: undo, time: .usual, nowMs: 1)
        XCTAssertEqual(pills.view.pill?.undo, second)
        XCTAssertNil(pills.artwork(number: second))
        XCTAssertNil(pills.artwork(number: first))
        XCTAssertEqual(pills.undo(number: first, nowMs: 2), [])
        XCTAssertEqual(pills.undo(number: second, nowMs: 2), [.putBack(undo)])
    }

    private func addToQueue(_ ids: [String], place: UpNextPlace, in pills: inout UndoPills, nowMs: UInt64) -> [UndoEffect] {
        let count = UInt32(ids.count)
        return pills.added(Addition(to: .upNext(place: place), selected: count, added: count), number: pills.nextNumber(),
                           undo: .addedToUpNext(ids: ids), time: .usual, nowMs: nowMs)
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
        let events = libraryRestorationEvents(before: before, current: model.view(language: "en"), removedTracks: ["removed"])
        XCTAssertEqual(events, [.addRelease(release: release), .addTrack(track: removed)])
        for event in events { _ = try model.update(event: event) }
        XCTAssertEqual(Set(model.view(language: "en").releases.map(\.feedGuid)), ["existing", "removed-release", "later"])
        XCTAssertEqual(model.view(language: "en").releases.first { $0.feedGuid == "existing" }?.title, "Updated")
        XCTAssertEqual(Set(model.view(language: "en").singleTracks.map(\.trackGuid)), ["removed", "added", "shared"])
        XCTAssertEqual(model.view(language: "en").singleTracks.first { $0.trackGuid == "shared" }?.title, "Updated")
        XCTAssertEqual(libraryRestorationEvents(before: before, current: model.view(language: "en"), removedTracks: ["removed"]), [])
    }

    func testUndoRestoresOnlyTheEpisodesThatTheActionRemoved() throws {
        let model = MusicIndexFFI.LibraryModel()
        let episodes = ["first", "second", "third"].map { id in
            LibraryTrack(group: .podcast, feedGuid: "show", trackGuid: id, title: id, artist: "Host",
                         releaseTitle: "Show", typeWord: "Episode",
                         audioURL: URL(string: "https://example.org/\(id)")!)
        }
        let show = LibraryRelease(group: .podcast, feedGuid: "show", title: "Show", artist: "Host",
                                  typeWord: "Show", tracks: episodes)
        _ = try model.update(event: .addRelease(release: show))
        let original = model.view(language: "en")

        func removeAndRestore(_ guid: String, keeping expected: [String]) throws {
            let before = model.view(language: "en")
            _ = try model.update(event: .removeTrack(trackGuid: guid))
            let after = model.view(language: "en")
            XCTAssertEqual(after.releases.map(\.feedGuid), ["show"])
            XCTAssertEqual(after.releases.first?.tracks.map(\.trackGuid), expected)
            XCTAssertEqual(after.lists.podcasts.shows.map(\.feedGuid), ["show"])
            let record = try XCTUnwrap(before.releases.first)
            let events = libraryRestorationEvents(before: before, current: after, removedTracks: [guid])
            XCTAssertEqual(events, [.restoreEpisodes(release: record, trackGuids: [guid])])
            for event in events { _ = try model.update(event: event) }
            XCTAssertEqual(model.view(language: "en"), before)
        }

        try removeAndRestore("second", keeping: ["first", "third"])
        XCTAssertEqual(model.view(language: "en"), original)
        _ = try model.update(event: .removeTrack(trackGuid: "first"))
        try removeAndRestore("third", keeping: ["second"])
        _ = try model.update(event: .removeTrack(trackGuid: "third"))
        try removeAndRestore("second", keeping: [])
        XCTAssertEqual(Set(model.view(language: "en").releases.first?.removedEpisodes ?? []), ["first", "third"])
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
        let data = ActionMessage.Undo.library(before: before, removedTracks: ["t"], downloads: [])
        guard case .library(let restored, _, _) = data else { return XCTFail("Missing Library contents") }
        XCTAssertNotEqual(changed, restored)
        XCTAssertEqual(restored, before)
    }
}
