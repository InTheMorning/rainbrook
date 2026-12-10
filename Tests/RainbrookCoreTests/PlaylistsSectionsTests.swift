import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class PlaylistsSectionsTests: XCTestCase {

    func testEmptySectionsStayHiddenExceptYourPlaylists() {
        var personal = PersonalPlaylists()
        let empty = PlaylistsSections(personal: personal, library: libraryFixture(), sort: .newest)
        XCTAssertEqual(empty.sections, [.yours])
        XCTAssertTrue(empty.personal.isEmpty)
        _ = personal.create(name: "Mine", tracks: [], now: Date())
        let mine = PlaylistsSections(personal: personal, library: libraryFixture(), sort: .newest)
        XCTAssertEqual(mine.sections, [.yours])
        XCTAssertEqual(mine.personal.map(\.name), ["Mine"])
    }

    func testCuratorsWithNoPublicPlaylistsGiveNoPublicSection() {
        let library = libraryFixture(follows: [Follow(kind: .curator, key: "curator", name: "Curator")])
        let model = PlaylistsSections(personal: PersonalPlaylists(), library: library, sort: .newest)
        XCTAssertEqual(model.sections, [.yours, .curators])
        XCTAssertTrue(model.publicRows.isEmpty)
    }


}
