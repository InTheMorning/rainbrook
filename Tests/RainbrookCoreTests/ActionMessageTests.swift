import Foundation
import XCTest
@testable import RainbrookCore

final class ActionMessageTests: XCTestCase {
    private struct Row: Identifiable, Equatable, Sendable {
        let id: String
        var title = "Original"
    }

    func testActionTextsForOneAndThreeItems() {
        for unit in [ActionUnit.track, .release] {
            let one = ActionMessageText.name(titles: ["Night Drive"], unit: unit)
            let many = ActionMessageText.name(titles: ["A", "B", "C"], unit: unit)
            let plural = unit == .track ? "3 tracks" : "3 releases"
            XCTAssertEqual(one, "\"Night Drive\"")
            XCTAssertEqual(many, plural)
            XCTAssertEqual(ActionMessageText.addedToLibrary(one), "Added \"Night Drive\" to the Library.")
            XCTAssertEqual(ActionMessageText.removedFromLibrary(one), "Removed \"Night Drive\" from the Library.")
            XCTAssertEqual(ActionMessageText.addedToLibrary(many), "Added \(plural) to the Library.")
            XCTAssertEqual(ActionMessageText.removedFromLibrary(many), "Removed \(plural) from the Library.")
        }
        XCTAssertEqual(ActionMessageText.playNext("\"Night Drive\"", count: 1), "\"Night Drive\" plays next.")
        XCTAssertEqual(ActionMessageText.playNext("3 releases", count: 3), "3 tracks play next.")
        XCTAssertEqual(ActionMessageText.addedToQueue("\"Night Drive\"", count: 1), "Added \"Night Drive\" to Up Next.")
        XCTAssertEqual(ActionMessageText.addedToQueue("3 releases", count: 3), "Added 3 tracks to Up Next.")
        XCTAssertEqual(ActionMessageText.count(1, unit: .track), "1 track")
        XCTAssertEqual(ActionMessageText.count(2, unit: .track), "2 tracks")
        XCTAssertEqual(ActionMessageText.count(1, unit: .release), "1 release")
        XCTAssertEqual(ActionMessageText.count(2, unit: .release), "2 releases")
        XCTAssertEqual(ActionMessageText.name(titles: [], unit: .track), "0 tracks")
    }

    func testPlaylistTextsForOneAndThreeTracks() {
        for (titles, name) in [(["Night Drive"], "\"Night Drive\""), (["A", "B", "C"], "3 tracks")] {
            let actual = ActionMessageText.name(titles: titles, unit: .track)
            XCTAssertEqual(actual, name)
            XCTAssertEqual(ActionMessageText.addedToPlaylist(actual, playlist: "Night"), "Added \(name) to \"Night\".")
            XCTAssertEqual(ActionMessageText.removedFromPlaylist(actual, playlist: "Night"), "Removed \(name) from \"Night\".")
        }
        XCTAssertEqual(ActionMessageText.createdPlaylist("Night"), "Created \"Night\".")
        XCTAssertEqual(ActionMessageText.moved("Night Drive", position: 1), "Moved \"Night Drive\" to position 1.")
        XCTAssertEqual(ActionMessageText.moved("Night Drive", position: 3), "Moved \"Night Drive\" to position 3.")
        XCTAssertEqual(ActionMessageText.deletedPlaylist("Night"), "Deleted \"Night\".")
    }

    func testPlaylistUndoKeepsStateAndOptionalReopenID() throws {
        let track = LibraryTrack(feedGuid: "f", trackGuid: "t", title: "T", artist: "A",
                                 releaseTitle: "R", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        var playlists = PersonalPlaylists()
        let id = try XCTUnwrap(playlists.create(name: "Night", tracks: [track, track], now: Date(timeIntervalSince1970: 100)))
        let before = playlists
        for reopen in [nil, id] as [UUID?] {
            let message = ActionMessage(anchorID: nil, text: "Changed", undo: .playlists(before: before, reopen: reopen))
            playlists.delete(id: id)
            guard case .playlists(let restored, let pageID) = message.undo else { return XCTFail("Missing playlists") }
            XCTAssertEqual(restored, before)
            XCTAssertEqual(pageID, reopen)
            XCTAssertNotEqual(playlists, restored)
            playlists = restored
        }
    }

    func testDownloadTextsForOneAndThreeItems() {
        for unit in [ActionUnit.track, .release] {
            for titles in [["Night Drive"], ["A", "B", "C"]] {
                let name = ActionMessageText.name(titles: titles, unit: unit)
                XCTAssertEqual(ActionMessageText.addedToLibraryDownloading(name), "Added \(name) to the Library. Downloading.")
                XCTAssertEqual(ActionMessageText.downloading(name), "Downloading \(name).")
                XCTAssertEqual(ActionMessageText.removedDownload(name), "Removed the download of \(name). It stays in the Library.")
            }
        }
    }

    func testDownloadUndoAndDeferredDeletionData() {
        let before = LibraryContents()
        let download = ActionMessage(anchorID: nil, text: "Downloading", undo: .download(before: before, trackGuids: ["t"]))
        XCTAssertEqual(download.undo, .download(before: before, trackGuids: ["t"]))
        XCTAssertTrue(download.deleteOnClear.isEmpty)
        let removal = ActionMessage(anchorID: "t", text: "Removed", undo: .keepDownloads, deleteOnClear: ["t"])
        XCTAssertEqual(removal.undo, .keepDownloads)
        XCTAssertEqual(removal.deleteOnClear, ["t"])
    }

    func testRemovedAnchorStaysAndOtherRemovedRowsLeave() {
        let before = ["A", "B", "C", "D"].map { Row(id: $0) }
        let after = [before[0], before[3]]
        let message = ActionMessage(anchorID: "B", text: "Removed", undo: .library(before: LibraryContents()))
        let rows = ActionRows.rows(before: before, after: after, message: message)
        XCTAssertEqual(rows.map(\.id), ["A", "B", "D"])
        guard case .message(let stored, let row) = rows[1] else { return XCTFail("Missing message") }
        XCTAssertEqual(stored, message)
        XCTAssertEqual(row, before[1])
        XCTAssertEqual(ActionRows.rows(before: before, after: after, message: nil).map(\.id), ["A", "D"])
    }

    func testSurvivingAnchorUsesUpdatedRowAndNewRowsKeepTheirOrder() {
        let before = [Row(id: "A"), Row(id: "B")]
        let after = [Row(id: "X"), Row(id: "B", title: "Updated"), Row(id: "Y")]
        let message = ActionMessage(anchorID: "B", text: "Added", undo: .queue(ids: [UUID()]))
        let rows = ActionRows.rows(before: before, after: after, message: message)
        XCTAssertEqual(rows.map(\.id), ["X", "B", "Y"])
        guard case .message(_, let row) = rows[1] else { return XCTFail("Missing message") }
        XCTAssertEqual(row.title, "Updated")
    }

    func testPageMessageUnknownAnchorAndRemovedLastRow() {
        let before = [Row(id: "A"), Row(id: "B")]
        for anchor in [nil, "unknown"] as [String?] {
            let message = ActionMessage(anchorID: anchor, text: "Added", undo: .queue(ids: []))
            let rows = ActionRows.rows(before: before, after: [before[0]], message: message)
            XCTAssertEqual(rows.map(\.id), ["A"])
            guard case .row = rows[0] else { return XCTFail("Unexpected message") }
        }
        let message = ActionMessage(anchorID: "B", text: "Removed", undo: .queue(ids: []))
        XCTAssertEqual(ActionRows.rows(before: before, after: [before[0]], message: message).map(\.id), ["A", "B"])
        XCTAssertEqual(ActionRows.rows(before: before, after: [], message: message).map(\.id), ["B"])
    }

    func testLibraryUndoKeepsReleaseAndSingleTracks() throws {
        let track = LibraryTrack(feedGuid: "f", trackGuid: "t", title: "T", artist: "A",
                                 releaseTitle: "R", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        let release = LibraryRelease(feedGuid: "f", title: "R", artist: "A", typeWord: "Album", tracks: [track])
        let before = LibraryContents(releases: [release], singleTracks: [track])
        var changed = before
        changed.removeTrack(trackGuid: "t")
        let message = ActionMessage(anchorID: "t", text: "Removed", undo: .library(before: before))
        guard case .library(let restored) = message.undo else { return XCTFail("Missing Library contents") }
        XCTAssertNotEqual(changed, restored)
        XCTAssertEqual(restored, before)
    }
}
