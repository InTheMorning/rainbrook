import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryPresentationTests: XCTestCase {
    func testOldLibraryKeepsReleaseArtistWhileArtistInputsAreMissing() throws {
        let source = MusicIndexFFI.LibraryModel()
        _ = try source.update(event: .load(library: nil, follows: nil))
        let release = LibraryRelease(group: .music, feedGuid: "old-release", title: "Release", artist: "Artist",
                                     typeWord: "Album", tracks: [], trackCount: 0)
        let saved = try source.update(event: .addRelease(release: release)).compactMap { effect -> Data? in
            guard case .saveLibrary(let json) = effect else { return nil }
            return json
        }.first
        let stored = try XCTUnwrap(saved)
        let oldFile = try removingArtistInputs(from: stored)

        let model = MusicIndexFFI.LibraryModel()
        _ = try model.update(event: .load(library: oldFile, follows: nil))
        let beforeAnswer = model.view(language: "en").lists
        XCTAssertEqual(beforeAnswer.artists.map(\.title), ["Artist"],
                       "Rainbrook ADR 0044 item 5: keep the release artist row while artist inputs are missing.")
        XCTAssertEqual(beforeAnswer.missingFeedGuids, ["old-release"],
                       "Rainbrook ADR 0044 item 5: report the release feed until its artist inputs arrive.")

        _ = try model.update(event: .setArtistInputs(
            feedGuid: "old-release",
            inputs: LibraryArtistInputs(releaseArtist: "Artist", releaseArtistSource: "itunes_author", publishers: [])
        ))
        let afterAnswer = model.view(language: "en").lists
        XCTAssertEqual(afterAnswer.artists.map(\.title), ["Artist"],
                       "Rainbrook ADR 0044 item 5: keep the release artist row after artist inputs arrive.")
        XCTAssertTrue(afterAnswer.missingFeedGuids.isEmpty,
                      "Rainbrook ADR 0044 item 5: clear the release feed after its artist inputs arrive.")
    }

    func testCuratorDetailUsesPlatformDateAndEntityColor() {
        let curator = LibraryCuratorData(roles: ["artist"], feedGuid: "c", title: "Artist",
                                         label: "Artist", role: "artist", count: 2, countText: "2 playlists",
                                         newestPlaylistAt: 0)
        let row = LibraryFollowRow(isExplicit: false, id: "curator:c", follow: Follow(kind: .curator, key: "c", name: "Artist"),
                                   title: "Artist", sortName: "Artist", sortDate: nil, curator: curator,
                                   note: nil, artworkUrl: nil, isFollowed: true,
                                   route: LibraryFollowRoute(kind: .curator, key: "c", name: "Artist"))
        XCTAssertEqual(row.detail(locale: Locale(identifier: "en_US"), timeZone: TimeZone(secondsFromGMT: 0)!),
                       "Artist · 2 playlists · Jan 1, 1970")
        XCTAssertEqual(row.entityColor, ColorTokens.artist)
        XCTAssertEqual(row.browserRoute, .curator(feedGuid: "c", name: "Artist"))
    }

    /// musicindex ADR 0158 R-AGREED-2 item 3: a curator with only other roles has the muted text color.
    func testACuratorWithOnlyOtherRolesHasTheMutedTextColor() {
        let curator = LibraryCuratorData(roles: ["studio"], feedGuid: "c", title: "Studio One",
                                         label: "Studio", role: "neutral", count: 1, countText: "1 playlist",
                                         newestPlaylistAt: 0)
        let row = LibraryFollowRow(isExplicit: false, id: "curator:c", follow: Follow(kind: .curator, key: "c", name: "Studio One"),
                                   title: "Studio One", sortName: "Studio One", sortDate: nil, curator: curator,
                                   note: nil, artworkUrl: nil, isFollowed: true,
                                   route: LibraryFollowRoute(kind: .curator, key: "c", name: "Studio One"))
        XCTAssertEqual(row.entityColor, ColorTokens.textMuted)
    }

    func testOnlyAFollowedRowWithNoNoteSaysFollowing() {
        func detail(isFollowed: Bool, note: String?) -> String {
            LibraryFollowRow(isExplicit: false, id: "playlist:p", follow: Follow(kind: .playlist, key: "p", name: "Mix"),
                             title: "Mix", sortName: "Mix", sortDate: nil, curator: nil,
                             note: note, artworkUrl: nil, isFollowed: isFollowed,
                             route: LibraryFollowRoute(kind: .playlist, key: "p", name: "Mix")).detail()
        }
        XCTAssertEqual(detail(isFollowed: false, note: nil), "")
        XCTAssertEqual(detail(isFollowed: true, note: nil), "Following")
        XCTAssertEqual(detail(isFollowed: false, note: "Artist"), "Artist")
        XCTAssertEqual(detail(isFollowed: true, note: "Artist"), "Artist")
    }

    /// musicindex ADR 0122 R-CLIENT-3 item 1.
    func testTheQueueItemOfATrackKeepsTheExplicitFlag() {
        var track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "Track", artist: "",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        XCTAssertFalse(track.queueItem.isExplicit)
        track.isExplicit = true
        XCTAssertTrue(track.queueItem.isExplicit)
    }

    func testATrackWithNoArtistShowsUnknownArtist() {
        var track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "Track", artist: "",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        track.medium = "music"
        XCTAssertEqual(track.creditLine?.text, "Unknown artist")
        XCTAssertEqual(track.creditLine?.fallback, true)
        XCTAssertNil(track.queueItem.artist)
        track.artist = "Artist"
        XCTAssertEqual(track.creditLine?.text, "Artist")
        XCTAssertEqual(track.queueItem.artist, "Artist")
        track.artist = ""
        track.group = .podcast
        XCTAssertNil(track.creditLine)
    }

    private func removingArtistInputs(from data: Data) throws -> Data {
        func removeInputs(_ value: Any) -> Any {
            if let values = value as? [Any] { return values.map(removeInputs) }
            guard var object = value as? [String: Any] else { return value }
            object.removeValue(forKey: "artistInputs")
            for (key, child) in object { object[key] = removeInputs(child) }
            return object
        }
        let object = try JSONSerialization.jsonObject(with: data)
        return try JSONSerialization.data(withJSONObject: removeInputs(object), options: [.sortedKeys])
    }
}
