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
