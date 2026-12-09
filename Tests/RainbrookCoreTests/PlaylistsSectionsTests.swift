import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class PlaylistsSectionsTests: XCTestCase {
    func testSectionsKeepPersonalCuratorsAndPublicInOrder() {
        var personal = PersonalPlaylists()
        _ = personal.create(name: "Zulu", tracks: [], now: Date(timeIntervalSince1970: 10))
        _ = personal.create(name: "Alpha", tracks: [], now: Date(timeIntervalSince1970: 20))
        let follows = FollowList(follows: [
            Follow(kind: .playlist, key: "followed", name: "Zulu"),
            Follow(kind: .curator, key: "curator", name: "Curator"),
            Follow(kind: .playlist, key: "linked", name: "Linked")
        ])
        let data = LibraryLists.PublicData(curators: [], playlists: [
            playlist("public", title: "Alpha"),
            playlist("linked", title: "Linked", publisher: "curator")
        ])
        let model = PlaylistsSections(personal: personal, follows: follows, sort: .aToZ, data: data)
        XCTAssertEqual(model.sections.map(\.title), ["Your playlists", "Curators you follow", "Public playlists"])
        XCTAssertEqual(model.personal.map(\.name), ["Alpha", "Zulu"])
        XCTAssertEqual(model.curators.map(\.follow.key), ["curator"])
        XCTAssertEqual(model.publicRows.map(\.follow.key), ["followed", "public"])
        XCTAssertEqual(model.publicRows.map(\.isFollowed), [true, false])
    }

    func testEmptySectionsStayHiddenExceptYourPlaylists() {
        var personal = PersonalPlaylists()
        let empty = PlaylistsSections(personal: personal, follows: FollowList(), sort: .newest)
        XCTAssertEqual(empty.sections, [.yours])
        XCTAssertTrue(empty.personal.isEmpty)
        _ = personal.create(name: "Mine", tracks: [], now: Date())
        let mine = PlaylistsSections(personal: personal, follows: FollowList(), sort: .newest)
        XCTAssertEqual(mine.sections, [.yours])
        XCTAssertEqual(mine.personal.map(\.name), ["Mine"])
    }

    func testCuratorsWithNoPublicPlaylistsGiveNoPublicSection() {
        let follows = FollowList(follows: [Follow(kind: .curator, key: "curator", name: "Curator")])
        let model = PlaylistsSections(personal: PersonalPlaylists(), follows: follows, sort: .newest,
                                     data: LibraryLists.PublicData(curators: [], playlists: []))
        XCTAssertEqual(model.sections, [.yours, .curators])
        XCTAssertTrue(model.publicRows.isEmpty)
    }

    func testPublicPlaylistsAppearWithoutFollows() {
        let model = PlaylistsSections(personal: PersonalPlaylists(), follows: FollowList(), sort: .newest,
                                     data: LibraryLists.PublicData(curators: [], playlists: [playlist("public", title: "Public")]))
        XCTAssertEqual(model.sections, [.yours, .publicList])
        XCTAssertEqual(model.publicRows.map(\.follow.key), ["public"])
    }

    private func playlist(_ id: String, title: String, publisher: String? = nil) -> RecentFeedRow {
        RecentFeedRow(id: id, feedGuid: id, title: title, imageUrl: nil, releaseDate: nil,
                      subtitle: nil, subtitleIsFallback: false,
                      confirmedPublisher: publisher.map { PublisherLink(feedGuid: $0, title: nil, role: nil, roleAgreement: nil) },
                      unconfirmedPublisher: nil)
    }
}
