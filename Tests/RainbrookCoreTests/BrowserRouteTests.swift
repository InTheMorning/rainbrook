import XCTest
@testable import RainbrookCore

final class BrowserRouteTests: XCTestCase {
    func testFollowUsesKindAndKeyOfADR0037FollowsItem3() {
        let routes: [(BrowserRoute, Follow.Kind, String)] = [
            (.artistName(key: "artist-key", name: "Name"), .artistName, "artist-key"),
            (.artistPublisher(feedGuid: "artist-feed", name: "Name"), .artistPublisher, "artist-feed"),
            (.playlist(feedGuid: "playlist-feed", title: "Name"), .playlist, "playlist-feed"),
            (.curator(feedGuid: "curator-feed", name: "Name"), .curator, "curator-feed")
        ]
        for (route, kind, key) in routes {
            XCTAssertEqual(route.follow, Follow(kind: kind, key: key, name: "Name"))
        }
        XCTAssertNil(BrowserRoute.release(feedGuid: "release-feed", title: "Name").follow)
    }

    func testRoutesKeepTheirNavigationIdentity() {
        let artist = BrowserRoute.artistName(key: "key", name: "Name")
        XCTAssertEqual(Set([artist, artist]).count, 1)
        XCTAssertNotEqual(artist, .artistPublisher(feedGuid: "key", name: "Name"))
        XCTAssertNotEqual(BrowserRoute.release(feedGuid: "key", title: "Title"), .playlist(feedGuid: "key", title: "Title"))
    }
}
