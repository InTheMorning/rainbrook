import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LinkStateTests: XCTestCase {
    func testRowMarkerUsesEachLibStateAndFallbackRing() {
        let cases: [(LinkState, LinkMarker)] = [
            (.confirmed, .filled), (.roleFromRelease, .hollow),
            (.claim, .hollowWithClaim), (.name, .none)
        ]
        for (state, marker) in cases {
            for hollow in [false, true] {
                XCTAssertEqual(rowLinkMarker(state: state, hollow: hollow), marker)
            }
        }
        XCTAssertEqual(rowLinkMarker(state: nil, hollow: true), .hollow)
        XCTAssertEqual(rowLinkMarker(state: nil, hollow: false), .filled)
    }

    func testHeaderLineUsesLibWordsAndSearchRoute() {
        for state: LinkState? in [.confirmed, .roleFromRelease, .claim, .name, nil] {
            let subtitle = PageSubtitle(text: "Band", isFallback: false, state: state, link: .search(query: "Band"))
            let values = HeaderLinkText(subtitle: subtitle)
            XCTAssertEqual(values.name, "Band")
            XCTAssertEqual(values.helpText, state.map { linkStateView(state: $0, language: "en").helpText } ?? "")
            if state == .roleFromRelease || state == .claim {
                XCTAssertEqual(values.name + values.stateText, linkRowText(state: state!, roleWord: "Band", language: "en"))
            } else {
                XCTAssertEqual(values.stateText, "")
            }
            XCTAssertEqual(values.route, .search(query: "Band"))
        }
    }

    /// Mechanical check 4 of musicindex ADR 0143 (R-LINKSTATE-2 item 5).
    func testReleaseHeaderNameWithNoArtistFeedOpensTheNamePage() async throws {
        let body = Data(#"{"data":{"feed_guid":"f","title":"Title","feed_url":"https://feed.example/rss","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"release_artist":"Écho Nord","release_artist_source":"itunes_author"},"pagination":{"has_more":false,"cursor":null},"meta":{"api_version":"1","node_pubkey":"node"}}"#.utf8)
        let http = FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: body)])
        let runner = ListRunner(list: FeedPage(baseUrl: "https://example.org"), http: http)
        let view = try await runner.resolved(kind: .release, feedGuid: "f", group: .music, explicitItems: .showAll)
        let values = HeaderLinkText(subtitle: try XCTUnwrap(view.header?.subtitle))
        XCTAssertEqual(values.route, .artistName(key: "écho nord", name: "Écho Nord"))
        XCTAssertEqual(values.name, "Écho Nord")
        XCTAssertEqual(values.stateText, "")
    }

    func testSearchTargetHasNoFollow() {
        let route = SearchListRowTarget.search(query: "Band").route
        XCTAssertEqual(route, .search(query: "Band"))
        XCTAssertNil(route.follow)
    }

    func testPublisherPageSeparatesListedWorksClaimsAndConflict() async throws {
        let body = Data(#"{"data":{"feed_guid":"pub","title":"Kiza G","feed_url":"https://feed.example/pub","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"image_url":"https://img.example/pub","description":"<p>About</p>","source_links":[{"entity_id":"pub","entity_type":"feed","extraction_path":"funding","link_type":"funding","observed_at":0,"position":0,"source":"rss","url_scheme_added":false,"url":"https://support.example","label":"Support"}],"publisher":[{"direction":"publisher_to_music","music_feed_guid":"r1","music_names_publisher":true,"publisher_feed_guid":"pub","publisher_link_resolution":"guid","publisher_lists_music":true,"reciprocal_declared":true,"remote_feed_guid":"r1","role_source":"default","two_way_validated":true,"role_agreement":"both","publisher_rel":"artist","music_rel":"artist","remote_feed_title":"One","remote_feed_image_url":"https://img.example/r1","newest_item_at":1700000000},{"direction":"publisher_to_music","music_feed_guid":"r2","music_names_publisher":true,"publisher_feed_guid":"pub","publisher_link_resolution":"guid","publisher_lists_music":true,"reciprocal_declared":true,"remote_feed_guid":"r2","role_source":"default","two_way_validated":true,"role_agreement":"none","publisher_rel":null,"music_rel":null,"remote_feed_title":null,"remote_feed_image_url":null,"newest_item_at":null},{"direction":"publisher_to_music","music_feed_guid":"r3","music_names_publisher":true,"publisher_feed_guid":"pub","publisher_link_resolution":"guid","publisher_lists_music":false,"reciprocal_declared":false,"remote_feed_guid":"r3","role_source":"default","two_way_validated":false,"role_agreement":"one_side","publisher_rel":null,"music_rel":"artist","remote_feed_title":"Three","remote_feed_image_url":null,"newest_item_at":1600000000},{"direction":"publisher_to_music","music_feed_guid":"r4","music_names_publisher":true,"publisher_feed_guid":"pub","publisher_link_resolution":"guid","publisher_lists_music":true,"reciprocal_declared":true,"remote_feed_guid":"r4","role_source":"default","two_way_validated":true,"role_agreement":"conflict","publisher_rel":"label","music_rel":"artist","remote_feed_title":"Four","remote_feed_image_url":null,"newest_item_at":null}]},"pagination":{"has_more":false},"meta":{"api_version":"1","node_pubkey":"node"}}"#.utf8)
        let http = FakeMusicIndexHTTP([.init(status: 200, retryAfter: nil, body: body)])
        let runner = ListRunner(list: FeedPage(baseUrl: "https://example.org"), http: http)
        let view = try await withThrowingTaskGroup(of: FeedPageView.self) { group in
            group.addTask { try await runner.resolved(kind: .artistPublisher, feedGuid: "pub", group: .music, explicitItems: .showAll) }
            group.addTask {
                try await Task.sleep(for: .seconds(3))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
        XCTAssertEqual(view.kind, .artistPublisher)
        XCTAssertEqual(view.works?.listed.map(\.feedGuid), ["r1", "r2"])
        XCTAssertEqual(view.works?.listed.map(\.state), [.confirmed, .roleFromRelease])
        XCTAssertEqual(view.works?.listed.first?.imageUrl, "https://img.example/r1")
        XCTAssertEqual(view.works?.claims.map(\.feedGuid), ["r3"])
        XCTAssertEqual(view.works?.claims.map(\.state), [.claim])
        let works = try XCTUnwrap(view.works)
        XCTAssertFalse((works.listed + works.claims).contains { $0.feedGuid == "r4" })
        let urls = await http.requestedURLs()
        XCTAssertEqual(urls.count, 1)
        XCTAssertEqual(view.header?.title, "Kiza G")
    }
}
