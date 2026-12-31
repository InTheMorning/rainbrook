import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// The crate case file owns the Reverse rule, the order and the names (musicindex ADR 0054 R-LIST-13 and R-LIST-14).
/// These tests check the limit that the app adds and the use of the crate.
final class TrackSectionTests: XCTestCase {
    func testLimitAndReverseBeforeLimit() {
        let section = TrackSection(kind: .release, count: 30)
        XCTAssertEqual(section.indexes(showsAll: false, reversed: false), Array(0..<25))
        XCTAssertEqual(section.indexes(showsAll: true, reversed: false), Array(0..<30))
        XCTAssertEqual(section.indexes(showsAll: false, reversed: true), Array((5..<30).reversed()))
        XCTAssertEqual(section.indexes(showsAll: true, reversed: true), Array((0..<30).reversed()))
        XCTAssertEqual(section.showAllTitle, "Show all 30")
        XCTAssertNil(TrackSection(kind: .release, count: 25).showAllTitle)
        XCTAssertEqual(TrackSection(kind: .release, count: 0).indexes(showsAll: false, reversed: true), [])
    }

    func testTheCrateGivesReverseFromTwoTracks() {
        XCTAssertNil(TrackSection(kind: .release, count: 1).reverseItem(reversed: false))
        XCTAssertNotNil(TrackSection(kind: .release, count: 2).reverseItem(reversed: false))
        let personal = TrackSection(kind: .personalPlaylist, count: 30)
        XCTAssertNotNil(personal.reverseItem(reversed: true))
        XCTAssertEqual(personal.indexes(showsAll: false, reversed: true), Array((5..<30).reversed()))
        XCTAssertFalse(pageActions(kind: .release, group: .music, canPlay: true, hasFunding: false, hasInformation: false, trackCount: 1, completeTracks: true, downloads: nil, library: nil, privateFeed: false, language: "en").menu.contains(.reverseOrder))
        XCTAssertTrue(pageActions(kind: .release, group: .music, canPlay: true, hasFunding: false, hasInformation: false, trackCount: 2, completeTracks: true, downloads: nil, library: nil, privateFeed: false, language: "en").menu.contains(.reverseOrder))
    }

    func testPersonalPlaylistReverseChangesDisplayAndDisablesMoves() {
        let stored = ["first", "second", "third"]
        let section = TrackSection(kind: .personalPlaylist, count: stored.count)
        XCTAssertEqual(section.reverseItem(reversed: false)?.title, "Reverse order")
        XCTAssertTrue(section.canMove(reversed: false))
        let reversed = section.indexes(showsAll: true, reversed: true).map { stored[$0] }
        XCTAssertEqual(reversed, ["third", "second", "first"])
        XCTAssertFalse(section.canMove(reversed: true))
        XCTAssertEqual(stored.firstIndex(of: reversed[0]), 2)
        XCTAssertEqual(section.indexes(showsAll: true, reversed: false).map { stored[$0] }, stored)
    }

    func testLibraryShowSortLeavesTheQueueInSourceOrder() {
        func episode(_ title: String, date: Int64) -> LibraryTrack {
            var track = LibraryTrack(group: .podcast, feedGuid: "show", trackGuid: title, title: title, artist: "",
                                     releaseTitle: "Show", typeWord: "Episode", durationSeconds: 42,
                                     audioURL: URL(string: "https://example.org/\(title).mp3")!)
            track.pubDate = date
            return track
        }
        let tracks = [episode("first", date: 1), episode("second", date: 2)]
        let queue = tracks.map(\.queueItem).map(\.trackGuid)
        let selections = readListSelections(json: nil, browseLayout: .tiles)
        let newest = libraryEpisodesList(tracks: tracks, selections: selections, language: "en")
        let oldest = libraryEpisodesList(tracks: tracks, selections: selections.selectSort(list: .episodes, sort: .oldest),
                                         language: "en")
        XCTAssertEqual(newest.orderedRows(in: tracks).map(\.trackGuid), ["second", "first"])
        XCTAssertEqual(oldest.orderedRows(in: tracks).map(\.trackGuid), ["first", "second"])
        XCTAssertEqual(tracks.map(\.queueItem).map(\.trackGuid), queue)
        XCTAssertEqual(queue, ["first", "second"])
    }

    func testInformationMovesSupportLinksOutOfTheReleaseMenu() {
        let release = pageActions(kind: .release, group: .music, canPlay: true, hasFunding: true, hasInformation: true,
                                  trackCount: 1, completeTracks: true, downloads: nil, library: nil, privateFeed: false, language: "en")
        let playlist = pageActions(kind: .publicPlaylist, group: .music, canPlay: true, hasFunding: true, hasInformation: false,
                                   trackCount: 1, completeTracks: true, downloads: nil, library: nil, privateFeed: false, language: "en")
        XCTAssertTrue(release.information)
        XCTAssertFalse(release.menu.contains(.supportLinks))
        XCTAssertFalse(playlist.information)
        XCTAssertTrue(playlist.menu.contains(.supportLinks))
    }

    func testPageDownloadsKeepsUnknownStatesAndChecksTheTrackCount() {
        let tracks: [(trackGuid: String?, playBlock: PlayBlock?)] =
            [("downloaded", nil), (nil, nil), ("unknown", .explicitSetting), ("waiting", nil)]
        let states: [String: LibraryItemState] = ["downloaded": .downloaded, "waiting": .queued]
        let complete = pageDownloads(tracks: tracks, trackCount: 4) { states[$0] }
        XCTAssertTrue(complete.complete)
        XCTAssertEqual(complete.states.map(\.state), [.downloaded, nil, nil, .queued])
        XCTAssertEqual(complete.states.map(\.playBlock), [nil, nil, .explicitSetting, nil])

        let incomplete = pageDownloads(tracks: tracks, trackCount: 5) { states[$0] }
        XCTAssertFalse(incomplete.complete)
        XCTAssertEqual(incomplete.states, complete.states)
    }

    func testPartlyDownloadedReleaseOffersBothDownloadEntries() {
        let downloads = pageDownloads(tracks: [("first", nil), ("second", nil)], trackCount: 2) {
            $0 == "first" ? .downloaded : .inLibrary
        }
        let actions = pageActions(kind: .release, group: .music, canPlay: true, hasFunding: true, hasInformation: false, trackCount: 2, completeTracks: true, downloads: downloads, library: nil, privateFeed: false, language: "en")
        XCTAssertEqual(actions.menu.filter { $0 == .download || $0 == .removeDownloads }, [.download, .removeDownloads])
        XCTAssertEqual(actions.downloadWord, "Download All")
        XCTAssertEqual(actions.removeDownloadsWord, "Remove All Downloads")
    }

    func testDownloadedPublicPlaylistOffersOnlyTheRemoveEntry() {
        let downloads = pageDownloads(tracks: [("first", nil), ("second", nil)], trackCount: 2) { _ in .downloaded }
        let actions = pageActions(kind: .publicPlaylist, group: .music, canPlay: true, hasFunding: false, hasInformation: false,
                                  trackCount: 2, completeTracks: true, downloads: downloads, library: nil, privateFeed: false, language: "en")
        XCTAssertFalse(actions.menu.contains(.download))
        XCTAssertTrue(actions.menu.contains(.removeDownloads))
        XCTAssertNil(actions.downloadWord)
        XCTAssertEqual(actions.removeDownloadsWord, "Remove All Downloads")
    }

    func testIncompletePersonalPlaylistOffersBothDownloadEntries() {
        let downloads = pageDownloads(tracks: [("first", nil)], trackCount: 2) { _ in .downloaded }
        let actions = pageActions(kind: .personalPlaylist, group: .music, canPlay: true, hasFunding: false, hasInformation: false,
                                  trackCount: 2, completeTracks: true, downloads: downloads, library: nil, privateFeed: false, language: "en")
        XCTAssertEqual(actions.menu.filter { $0 == .download || $0 == .removeDownloads }, [.download, .removeDownloads])
        XCTAssertEqual(actions.downloadWord, "Download All")
        XCTAssertEqual(actions.removeDownloadsWord, "Remove All Downloads")
    }

    func testArtistPageDownloadEntriesUseTheTracksOfListedReleases() {
        func release(_ guid: String, trackCount: Int = 1) -> LibraryRelease {
            let track = LibraryTrack(group: .music, feedGuid: guid, trackGuid: "\(guid)-track", title: "Track",
                                     artist: "Artist", releaseTitle: guid, typeWord: "Track",
                                     audioURL: URL(string: "https://audio.invalid/track.mp3")!)
            return LibraryRelease(group: .music, feedGuid: guid, title: guid, artist: "Artist",
                                  typeWord: "Album", tracks: [track], trackCount: trackCount)
        }

        let first = release("first")
        let second = release("second")
        let unrelated = release("unrelated")
        let cases: [(releases: [LibraryRelease], states: [LibraryItemState], complete: Bool, menu: [PageMenuItem])] = [
            ([first, second, unrelated], [.downloaded, .inLibrary], true, [.download, .removeDownloads]),
            ([first, second], [.downloaded, .downloaded], true, [.removeDownloads]),
            ([first], [.downloaded], false, [.download, .removeDownloads]),
            ([first, release("second", trackCount: 2)], [.downloaded, .downloaded], false, [.download, .removeDownloads]),
            ([unrelated], [], false, [.download, .removeDownloads]),
        ]
        for (releases, states, complete, menu) in cases {
            let result = artistPageDownloads(releaseGuids: ["first", "second"], releases: releases,
                                             playBlock: { _ in nil }) { guid in
                switch guid {
                case "first-track": .downloaded
                case "second-track": states.last
                default: nil
                }
            }
            XCTAssertEqual(result.trackCount, states.count)
            XCTAssertEqual(result.downloads.complete, complete)
            XCTAssertEqual(result.downloads.states.map(\.state), states.map(Optional.some))
            let actions = pageActions(kind: .artist, group: .music, canPlay: true, hasFunding: false, hasInformation: false,
                                      trackCount: UInt32(result.trackCount), completeTracks: true, downloads: result.downloads, library: nil, privateFeed: false, language: "en")
            XCTAssertEqual(actions.menu.filter { $0 == .download || $0 == .removeDownloads }, menu)
        }
    }

    /// musicindex ADR 0164 R-EXPLICIT-3 item 7: a blocked track does not make **Download All** show.
    func testABlockedTrackDoesNotOfferDownloadAll() {
        func menu(_ tracks: [(trackGuid: String?, playBlock: PlayBlock?)]) -> [PageMenuItem] {
            let downloads = pageDownloads(tracks: tracks, trackCount: tracks.count) {
                $0 == "downloaded" ? .downloaded : .inLibrary
            }
            return pageActions(kind: .release, group: .music, canPlay: true, hasFunding: false, hasInformation: false,
                               trackCount: UInt32(tracks.count), completeTracks: true, downloads: downloads, library: nil, privateFeed: false, language: "en")
                .menu.filter { $0 == .download || $0 == .removeDownloads }
        }
        XCTAssertEqual(menu([("downloaded", nil), ("blocked", .explicitSetting)]), [.removeDownloads])
        XCTAssertEqual(menu([("open", nil), ("blocked", .explicitSetting)]), [.download])
        XCTAssertEqual(menu([("blocked", .explicitSetting)]), [])
    }

    /// ADR 0044 item 54: with no answer of the index, the stored tracks of a Library release give the rows and the
    /// actions of its page.
    func testStoredTracksGiveTheActionsWithNoAnswerOfTheIndex() throws {
        func track(_ guid: String, explicit: Bool = false) -> LibraryTrack {
            var track = LibraryTrack(group: .music, feedGuid: "r", trackGuid: guid, title: "Track \(guid)", artist: "",
                                     releaseTitle: "Release", typeWord: "EP", durationSeconds: 42,
                                     audioURL: URL(string: "https://example.org/\(guid).mp3")!)
            track.isExplicit = explicit
            return track
        }
        func actions(_ rows: [FeedPageRow], state: LibraryItemState = .inLibrary) -> PageActions {
            let downloads = pageDownloads(tracks: rows.map { ($0.trackGuid, $0.playBlock) }, trackCount: rows.count) { _ in state }
            return pageActionsWithNoAnswer(kind: .release, rows: rows, downloads: downloads,
                                           library: PageLibrary(inLibrary: true, canAdd: false), group: .music)
        }
        let release = LibraryRelease(group: .music, feedGuid: "r", title: "Release", artist: "Artist", typeWord: "EP",
                                     tracks: [track("blocked", explicit: true), track("a"), track("b")])
        let found = try XCTUnwrap(LibraryRelease.forActions(feedGuid: "r", page: nil, library: [release]))
        let rows = found.storedRows(showExplicit: false)
        XCTAssertEqual(rows.map(\.trackGuid), ["blocked", "a", "b"])
        XCTAssertEqual(rows.map(\.playBlock), [.explicitSetting, nil, nil])
        let queue = try XCTUnwrap(rows.queue(startingAt: 2))
        XCTAssertEqual(queue.items.map(\.trackGuid), ["a", "b"])
        XCTAssertEqual(queue.start, 1)

        let open = actions(rows)
        XCTAssertEqual(open.play, .available)
        for item in [PageMenuItem.playNext, .addToQueue, .download, .addToPlaylist, .select, .removeFromLibrary] {
            XCTAssertTrue(open.menu.contains(item), "\(item)")
        }
        XCTAssertFalse(actions(rows, state: .downloaded).menu.contains(.download))

        let blocked = actions(Array(rows.prefix(1)))
        XCTAssertEqual(blocked.play, .notAvailable)
        XCTAssertFalse(blocked.menu.contains(.addToQueue))
        XCTAssertFalse(actions([]).menu.contains(.addToQueue))
    }

    /// ADR 0044 item 54: with no answer of the index, the header and the footer have the stored values of the release.
    func testStoredReleaseGivesTheHeaderAndTheFooterWithNoAnswerOfTheIndex() throws {
        let track = LibraryTrack(group: .music, feedGuid: "r", trackGuid: "a", title: "Track", artist: "",
                                 releaseTitle: "Release", typeWord: "EP", durationSeconds: 120,
                                 audioURL: URL(string: "https://example.org/a.mp3")!)
        var release = LibraryRelease(group: .music, feedGuid: "r", title: "Release", artist: "Artist", typeWord: "EP",
                                     releaseDate: Date(timeIntervalSince1970: 1_764_892_800), tracks: [track, track])
        XCTAssertEqual(release.storedSubtitle?.text, "Artist")
        XCTAssertNil(release.storedSubtitle?.link)
        let line = try XCTUnwrap(release.storedMetadataLine)
        XCTAssertEqual(PageHeaderText.metadata(line, locale: Locale(identifier: "en_US"),
                                               timeZone: TimeZone(identifier: "UTC")!), "EP · 2025")
        XCTAssertEqual(release.storedFooter, PageFooter(date: 1_764_892_800, total: "2 tracks, 4 min"))

        release.releaseDate = nil
        XCTAssertNil(release.storedMetadataLine?.date)
        XCTAssertNil(release.storedFooter?.date)

        release.artistInputs = LibraryArtistInputs(releaseArtist: "Stated", releaseArtistSource: nil, publishers: [])
        XCTAssertEqual(release.storedSubtitle?.text, "Stated")
    }

    /// musicindex ADR 0054 R-LIST-14 items 1 to 3, and ADR 0166 R-PAGEHEADER-1 item 3 for the visible words. The name of the sequence is only the
    /// accessible name, and the check mark is the reversed state.
    func testReverseItemShowsTheWordAndNamesTheSequenceForAssistiveTechnology() {
        let release = TrackSection(kind: .release, count: 8).reverseItem(reversed: false)
        XCTAssertEqual(release?.title, "Reverse order")
        XCTAssertEqual(release?.accessibleName, "Reverse, now Track Order")
        XCTAssertEqual(release?.isOn, false)
        let playlist = TrackSection(kind: .publicPlaylist, count: 8).reverseItem(reversed: true)
        XCTAssertEqual(playlist?.accessibleName, "Reverse, now Playlist Order, Reversed")
        XCTAssertEqual(playlist?.isOn, true)
        XCTAssertEqual(TrackSection.footer(hasGrayTrack: true), "A gray track cannot play.")
        XCTAssertNil(TrackSection.footer(hasGrayTrack: false))
    }
}
