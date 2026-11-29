import Foundation
import XCTest
@testable import RainbrookCore

final class RemoteValueDisplayTests: XCTestCase {
    func testMapsCapturePayloads() throws {
        let music = #"{"type":"music","title":"The Human Sea","line":["The Northerns","The Northerns"],"image":"https://music.behindthesch3m3s.com/wp-content/uploads/The%20Northerns/8dmY.png","eventGuid":"1873a383-d918-44e1-b6ff-c3598189dab6","blockGuid":"81c2c6c8-d24d-4fa1-8556-a20cffa394b6"}"#
        let chapter = #"{"type":"chapter","title":"HGH 160 ⚡︎ 11-26-26","line":["DeMu for YOU!","Homegrown Hits features exclusively decentralized music (DeMu) hosted by the musicians on their own RSS feeds. When you boost a DeMu track, sats go straight to the artists involved.\n"],"image":"https://feed.homegrownhits.xyz/assets/images/episode-160.GIF","eventGuid":"1873a383-d918-44e1-b6ff-c3598189dab6","blockGuid":"2a4bd70a-fa18-4b74-81a1-032729a7623d"}"#
        let podcast = #"{"type":"podcast","title":"Homegrown Hits","line":["Text - click to edit","Text - click to edit"],"image":"https://feed.homegrownhits.xyz/assets/images/episode-154.gif","eventGuid":"1873a383-d918-44e1-b6ff-c3598189dab6","blockGuid":"77c49a99-f0a1-4759-94c3-1fb875b6e172"}"#
        XCTAssertEqual(RemoteValueDisplay.track(fromPayload: Data(music.utf8)), TrackDisplay(artist: "The Northerns", title: "The Human Sea", artwork: .url(URL(string: "https://music.behindthesch3m3s.com/wp-content/uploads/The%20Northerns/8dmY.png")!), value: .init(eventGuid: "1873a383-d918-44e1-b6ff-c3598189dab6", blockGuid: "81c2c6c8-d24d-4fa1-8556-a20cffa394b6"), album: "The Northerns"))
        XCTAssertEqual(RemoteValueDisplay.track(fromPayload: Data(chapter.utf8))?.artist, "")
        XCTAssertEqual(RemoteValueDisplay.track(fromPayload: Data(podcast.utf8))?.album, nil)
        XCTAssertNil(RemoteValueDisplay.track(fromPayload: Data("{}".utf8)))
    }
}
