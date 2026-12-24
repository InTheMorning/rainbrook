import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0112 R-QUERY-19 and R-QUERY-20.
final class SearchNameListTests: XCTestCase {
    private let options = SearchPlanOptions(sendExclusionsOnly: true, searchMedium: true, searchRoleFilter: true)

    private func fields(_ text: String) -> SearchFields {
        SearchFields(text: text, cursor: text.utf16.count, options: options)
    }

    func testTheFieldSelectsItsList() {
        XCTAssertEqual(fields("artist:a").nameList, .artists)
        XCTAssertEqual(fields("release:a").nameList, .releases)
        XCTAssertEqual(fields("host:a").nameList, .hosts)
        XCTAssertNil(fields("title:a").nameList)
        XCTAssertNil(fields("").nameList)
    }

    /// musicindex ADR 0118 R-QUERY-7 item 2 and ADR 0112 R-QUERY-19 item 3.
    func testTheLibraryGivesNamesAfterArtistAndRelease() throws {
        let library = try libraryModel()
        XCTAssertEqual(fields("artist:av").libraryNames(in: library).map(\.name), ["Ava Lark"])
        XCTAssertEqual(fields("release:av").libraryNames(in: library).map(\.name), ["Avenue"])
        for text in ["host:av", "title:av", "av", "artist:", ""] {
            XCTAssertEqual(fields(text).libraryNames(in: library), [], text)
        }
    }

    /// musicindex ADR 0128 R-QUERY-25 item 7.
    func testTheSavedFilterKeepsEachLibraryRowAndName() throws {
        let library = try libraryModel()
        let io = LibraryIO(model: library, save: { _ in })
        _ = try io.apply(.search(text: "av"))
        let before = library.view(language: "en").lists
        XCTAssertFalse(before.releases.isEmpty)
        XCTAssertFalse(before.search.isEmpty)
        let filter = ListFilter(showExplicit: true, text: "-artist:\"Ava Lark\" role:artist", fields: FilterFields(search: [:], lists: [:]))
        _ = try io.apply(.filter(filter: filter))
        XCTAssertEqual(library.view(language: "en").lists, before)
        XCTAssertEqual(fields("artist:av").libraryNames(in: library).map(\.name), ["Ava Lark"])
        XCTAssertEqual(fields("release:av").libraryNames(in: library).map(\.name), ["Avenue"])
    }

    /// musicindex ADR 0112 R-QUERY-19 item 2: each row states its source, so equal names stay two rows.
    func testAnEqualLibraryNameAndNodeNameStayTwoRows() throws {
        var fields = fields("artist:av")
        fields.setNames(library: fields.libraryNames(in: try libraryModel()),
                        node: [ArtistNameListRow(isExplicit: false, id: "ava lark", name: "Ava Lark", feedGuid: nil, imageUrl: nil)])
        let names = fields.rows.compactMap { row -> SearchNameRow? in if case .name(let name) = row { name } else { nil } }
        XCTAssertEqual(names.map(\.name), ["Ava Lark", "Ava Lark"])
        XCTAssertEqual(names.map(\.source.text), ["Library", "Music Index"])
        XCTAssertEqual(Set(names.map(\.id)).count, 2)
    }

    private func libraryModel() throws -> MusicIndexFFI.LibraryModel {
        let model = MusicIndexFFI.LibraryModel()
        _ = try model.update(event: .load(library: Data(#"""
        {"releases": [{"feedGuid": "r", "title": "Avenue", "artist": "Ava Lark", "typeWord": "Album",
          "releaseKind": "album", "trackCount": 1, "tracks": [{"feedGuid": "r", "trackGuid": "t", "title": "Song",
          "artist": "Ava Lark", "releaseTitle": "Avenue", "typeWord": "Album",
          "audioURL": "https://audio.example/t.mp3"}]}], "singleTracks": []}
        """#.utf8), follows: nil))
        return model
    }

    func testHostRowsNeedTheCapability() {
        let without = nodeOptions(status: 200, body: Data(#"{"capabilities":[]}"#.utf8))
        let with = nodeOptions(status: 200, body: Data(#"{"capabilities":["host_list"]}"#.utf8))
        XCTAssertFalse(SearchNameList.hosts.isAvailable(without))
        XCTAssertTrue(SearchNameList.hosts.isAvailable(with))
        XCTAssertTrue(SearchNameList.artists.isAvailable(without))
        XCTAssertTrue(SearchNameList.releases.isAvailable(without))
    }

    func testEachListReadsItsRoute() {
        for (list, path) in [(SearchNameList.artists, "/v1/artist-names"), (.releases, "/v1/feeds/by-name"),
                             (.hosts, "/v1/hosts")] {
            let effects = list.list(baseUrl: "https://node.example").update(event: .open(prefix: "a"))
            let urls = effects.compactMap { effect -> String? in
                if case .send(_, let url, _) = effect { url } else { nil }
            }
            XCTAssertEqual(urls.count, 1)
            XCTAssertTrue(urls.first?.contains(path) == true, "\(list) reads \(urls)")
        }
    }
}
