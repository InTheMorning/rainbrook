import MusicIndexFFI
import XCTest
@testable import RainbrookCore

/// musicindex ADR 0173: the inputs that the app gives to `playerLines`. The crate tests the routes and the colors.
@MainActor
final class PlayerLinesTests: XCTestCase {
    private actor Index {
        var answers: [PlayFeed?]
        var reads: [String] = []
        private var gates: [CheckedContinuation<Void, Never>] = []
        private let holdsFirst: Bool

        init(_ answers: [PlayFeed?], holdsFirst: Bool = false) {
            self.answers = answers
            self.holdsFirst = holdsFirst
        }

        func read(_ source: PlayerSongFeed) async -> PlayFeed? {
            let answer = answers.isEmpty ? nil : answers.removeFirst()
            reads.append(source.feedGuid)
            if holdsFirst, reads.count == 1 { await withCheckedContinuation { gates.append($0) } }
            return answer
        }

        func open() { gates.forEach { $0.resume() }; gates = [] }
    }

    private func feed(_ guid: String, title: String? = "Release") -> PlayFeed {
        PlayFeed(title: title, websiteUrl: nil, npub: nil, feedUrl: nil, feedGuid: guid)
    }

    private func model(_ index: Index) -> FeedOfPlay { FeedOfPlay(read: { await index.read($0) }, changed: {}) }

    private func wait(_ condition: () async -> Bool) async {
        for _ in 0..<2000 {
            if await condition() { return }
            try? await Task.sleep(for: .milliseconds(1))
        }
        XCTFail("The condition did not become true.")
    }

    func testOneReadForEachSourceAndANewSongReadsAgainAfterAFailure() async {
        let index = Index([nil, feed("a")])
        let play = model(index)
        let source = PlayerSongFeed(feedGuid: "a", group: .music)
        play.show(source, title: "One")
        await wait { await index.reads.count == 1 }
        for _ in 0..<20 { await Task.yield() }
        try? await Task.sleep(for: .milliseconds(20))
        play.show(source, title: "One")
        try? await Task.sleep(for: .milliseconds(20))
        var reads = await index.reads
        XCTAssertEqual(reads, ["a"])
        play.show(source, title: "Two")
        await wait { play.feed != nil }
        play.show(source, title: "Three")
        try? await Task.sleep(for: .milliseconds(20))
        reads = await index.reads
        XCTAssertEqual(reads, ["a", "a"])
        XCTAssertEqual(play.feed?.feedGuid, "a")
    }

    func testAFailureAfterTheNextSongOfTheSameFeedReadsAgain() async {
        let index = Index([nil, feed("a")], holdsFirst: true)
        let play = model(index)
        let source = PlayerSongFeed(feedGuid: "a", group: .music)
        play.show(source, title: "One")
        await wait { await index.reads.count == 1 }
        play.show(source, title: "Two")
        await index.open()
        await wait { play.feed != nil }
        let reads = await index.reads
        XCTAssertEqual(reads, ["a", "a"])
    }

    func testADifferentNodeReadsAgain() async {
        let index = Index([feed("a", title: "Old"), feed("a", title: "New")], holdsFirst: true)
        let play = model(index)
        play.show(PlayerSongFeed(feedGuid: "a", group: .music), title: "One")
        await wait { await index.reads.count == 1 }
        play.readAgain()
        await wait { play.feed?.title == "New" }
        await index.open()
        try? await Task.sleep(for: .milliseconds(20))
        XCTAssertEqual(play.feed?.title, "New")
    }

    func testAnAnswerOfAnEarlierSourceGivesNoValue() async {
        let index = Index([feed("a"), feed("b")], holdsFirst: true)
        let play = model(index)
        play.show(PlayerSongFeed(feedGuid: "a", group: .music), title: "One")
        await wait { await index.reads == ["a"] }
        play.show(PlayerSongFeed(feedGuid: "b", group: .music), title: "Two")
        await wait { play.feed?.feedGuid == "b" }
        await index.open()
        try? await Task.sleep(for: .milliseconds(20))
        XCTAssertEqual(play.feed?.feedGuid, "b")
        play.show(nil, title: "")
        XCTAssertNil(play.feed)
        XCTAssertNil(play.source)
    }

    private func payload(_ blockGuid: String, title: String = "Song", dead: Bool = false) -> RelayValuePayload {
        let json = #"{"title":"\#(title)","eventGuid":"event","blockGuid":"\#(blockGuid)","value":{"destinations":"#
            + #"[{"type":"lnaddress","address":"name@merchant.io","split":100}]}}"#
        var payload = try! decodeLiveValue(body: Data(json.utf8))!
        payload.feedGuid = "song-feed"
        payload.itemGuid = "song-item"
        payload.isDeadBlock = dead
        return payload
    }

    func testALivePayloadGivesTheFeedOfItsSong() {
        let track = RelayTrackDisplay.fixture(
            artist: "Artist", title: "Song", artwork: nil, value: RelayValueIdentity(eventGuid: "event", blockGuid: "block")
        )
        let pairing = BoostPairing()
        pairing.receive(payload: payload("block"), audioAt: nil, liveAt: nil)
        XCTAssertEqual(TrackActions(track: track, valueEnded: false, pairing: pairing).songFeed,
                       PlayerSongFeed(feedGuid: "song-feed", group: .music))
        XCTAssertEqual(TrackActions(track: track, valueEnded: false, pairing: pairing).songTrack, "song-item")
        XCTAssertNil(TrackActions(track: track, valueEnded: true, pairing: pairing).songTrack)
        XCTAssertNil(TrackActions(track: track, valueEnded: true, pairing: pairing).songFeed)
        XCTAssertNil(TrackActions(onDemandTarget: nil).songFeed)
        pairing.receive(payload: payload("dead", dead: true), audioAt: nil, liveAt: nil)
        XCTAssertNil(TrackActions(track: track, valueEnded: false, pairing: pairing).songFeed)
    }

    /// A song with no recipients cannot get a boost, but its lines open its pages.
    func testASongWithNoRecipientsGivesItsFeedAndNoBoost() {
        let track = RelayTrackDisplay.fixture(
            artist: "Artist", title: "Song", artwork: nil, value: RelayValueIdentity(eventGuid: "event", blockGuid: "block")
        )
        var song = payload("block")
        song.isPayable = false
        let pairing = BoostPairing()
        pairing.receive(payload: song, audioAt: nil, liveAt: nil)
        let actions = TrackActions(track: track, valueEnded: false, pairing: pairing)
        XCTAssertNil(actions.boostTarget)
        XCTAssertEqual(actions.songFeed, PlayerSongFeed(feedGuid: "song-feed", group: .music))
        XCTAssertEqual(actions.song?.feedGuid, "song-feed")
        XCTAssertEqual(actions.songTitle, "Song")
    }

    /// The title alone can name a different song. Thus it gives no boost and opens no page (ADR 0026 §The title pairing).
    func testOnlyTheFullKeyGivesABoostAndAFeed() {
        let track = RelayTrackDisplay.fixture(artist: "Artist", title: "Song", artwork: nil)
        let pairing = BoostPairing()
        pairing.receive(payload: payload("block"), audioAt: nil, liveAt: nil)
        var actions = TrackActions(track: track, valueEnded: false, pairing: pairing)
        XCTAssertNil(actions.boostTarget)
        XCTAssertNil(actions.songFeed)
        XCTAssertNil(actions.song)
        pairing.receive(payload: payload("full", title: "Artist - Song"), audioAt: nil, liveAt: nil)
        actions = TrackActions(track: track, valueEnded: false, pairing: pairing)
        XCTAssertNotNil(actions.boostTarget)
        XCTAssertEqual(actions.songFeed, PlayerSongFeed(feedGuid: "song-feed", group: .music))
    }

    func testTheBoostRecordAndTheLinesUseOneReadAndANewNodeReadsAgain() async {
        let index = Index([feed("a"), nil, feed("a", title: "Other node")], holdsFirst: true)
        let reads = IndexFeedReads { await index.read($0) }
        let source = PlayerSongFeed(feedGuid: "a", group: .music)
        let record = Task { await reads.feed(source) }
        let lines = FeedOfPlay(read: { await reads.feed($0) }, changed: {})
        lines.show(source, title: "One")
        await wait { await index.reads.count == 1 }
        try? await Task.sleep(for: .milliseconds(20))
        await index.open()
        let kept = await record.value
        XCTAssertEqual(kept?.title, "Release")
        await wait { lines.feed != nil }
        var count = await index.reads.count
        XCTAssertEqual(count, 1)
        reads.nodeChanged()
        lines.readAgain()
        await wait { await index.reads.count == 2 }
        try? await Task.sleep(for: .milliseconds(20))
        XCTAssertNil(lines.feed)
        // The failed read is not kept.
        lines.show(source, title: "Two")
        await wait { lines.feed?.title == "Other node" }
        count = await index.reads.count
        XCTAssertEqual(count, 3)
    }

    func testTheAlbumLineOfAQueueTrackIsTheTitleOfItsFeed() {
        func album(_ feed: PlayFeed?, group: MediumGroup = .music, song: Bool = false) -> String? {
            let item = QueueItem(group: group, feedGuid: "a", trackGuid: "t", title: "Track",
                                 audioURL: URL(string: "https://example.com/song.mp3")!)
            return PlayerLayout.queueAlbum(item: item, hasShownSong: song, feed: feed)
        }
        XCTAssertEqual(album(feed("a")), "Release")
        XCTAssertNil(album(nil))
        XCTAssertNil(album(feed("b")))
        XCTAssertNil(album(feed("a", title: "")))
        XCTAssertNil(album(feed("a"), group: .podcast))
        XCTAssertNil(album(feed("a"), song: true))
    }

    private func queueLines(_ group: MediumGroup, feedGuid: String = "a", song: Bool = false, feed: PlayFeed?) -> PlayerLines {
        let item = QueueItem(group: group, feedGuid: feedGuid, trackGuid: "t", title: "Item",
                             audioURL: URL(string: "https://example.com/song.mp3")!)
        return playerLines(input: .queue(item: item, title: song ? "Song" : "Item", artist: "Host", hasShownSong: song, feed: feed))
    }

    func testTheLinesOfAnEpisodeOpenTheEpisodeAndTheShow() {
        let lines = queueLines(.podcast, feed: feed("a", title: "Show"))
        XCTAssertEqual(lines.title?.route, .podcast(target: .episode(feedGuid: "a", trackGuid: "t", title: "Item")))
        XCTAssertEqual(lines.artist?.route, .podcast(target: .show(feedGuid: "a", title: "Show")))
        XCTAssertEqual(lines.showTitle, "Show")
        XCTAssertEqual(lines.release?.browserRoute, .podcast(target: .show(feedGuid: "a", title: "Show")))
        XCTAssertFalse(lines.titleAccent || lines.artistAccent || lines.releaseAccent)
    }

    func testASongOfAnEpisodeHasOnlyTheLinkOfTheShow() {
        let lines = queueLines(.podcast, song: true, feed: feed("a", title: "Show"))
        XCTAssertNil(lines.title)
        XCTAssertNil(lines.artist)
        XCTAssertEqual(lines.showTitle, "Show")
        XCTAssertNotNil(lines.release)
    }

    func testTheTitleOfATrackOpensItsReleaseAndAPrivateTrackHasNoLink() {
        XCTAssertEqual(queueLines(.music, feed: nil).title?.route, .release(feedGuid: "a", title: "Item", trackGuid: "t"))
        let hidden = queueLines(.music, feedGuid: "private:a", feed: nil)
        XCTAssertNil(hidden.title)
        XCTAssertNil(hidden.release)
    }

    /// musicindex ADR 0173 R-PLAYERLINK-5. The queue gives the page back after a store and a load.
    func testTheTitleOfTheTopBarOpensThePageOfTheContext() throws {
        func opened(_ page: QueuePage?) throws -> PlayerPage? {
            let queue = PlaybackQueue()
            let item = QueueItem(group: .music, feedGuid: "a", trackGuid: "t", title: "T", audioURL: URL(string: "https://example.com/a.mp3")!)
            _ = queue.update(event: .startContext(items: [item], index: 0, title: "Context", clearUpNext: false, page: page))
            let stored = PlaybackQueue.read(bytes: queue.toJson()).view()
            return sourceName(liveItem: nil, queueContextTitle: stored.contextTitle, stationName: "Station", appName: "App",
                              queueContextPage: stored.contextPage).playerPage
        }
        let same: [BrowserRoute] = [
            .artistName(key: "k", name: "N"), .artistPublisher(feedGuid: "p", name: "N"), .curator(feedGuid: "c", name: "C"),
            .release(feedGuid: "r", title: "Context"), .playlist(feedGuid: "l", title: "Context"),
            .podcast(target: .show(feedGuid: "s", title: "Context")), .personalPlaylist(id: "id \"1\"", name: "Context"),
            .privateRelease(feedGuid: "private:r", title: "Context"),
        ]
        for route in same { XCTAssertEqual(try opened(route.queuePage(title: "Context")), .route(route)) }
        XCTAssertEqual(try opened(BrowserRoute.release(feedGuid: "r", title: "Old", trackGuid: "t").queuePage(title: "Context")),
                       .route(.release(feedGuid: "r", title: "Context")))
        XCTAssertEqual(try opened(BrowserRoute.podcast(target: .episode(feedGuid: "s", trackGuid: "e", title: "E")).queuePage(title: "Context")),
                       .route(.podcast(target: .show(feedGuid: "s", title: "Context"))))
        XCTAssertEqual(try opened(QueueContextPage.singlesOfArtist(feedGuid: "p").queuePage),
                       .route(.artistPublisher(feedGuid: "p", name: "Context", section: .singles)))
        XCTAssertEqual(try opened(QueueContextPage.singlesOfName(key: "k").queuePage),
                       .route(.artistName(key: "k", name: "Context", section: .singles)))
        XCTAssertEqual(try opened(QueueContextPage.library.queuePage), .library)
        XCTAssertEqual(try opened(QueueContextPage.libraryShow(feedGuid: "s").queuePage), .libraryShow(feedGuid: "s", title: "Context"))
        XCTAssertNil(try opened(nil))
        XCTAssertNil(try opened(.app(value: "a value of a later version")))
    }

    func testAStationFromAFeedOpensItsPageAndATypedStationDoesNot() {
        func source(_ kind: StationKind) -> SourceName {
            sourceName(liveItem: nil, queueContextTitle: nil, stationName: "Station", appName: "App", station: kind)
        }
        let feed = source(.feed(group: .music, feedGuid: "f"))
        XCTAssertEqual(feed.playerPage, .route(.release(feedGuid: "f", title: "Station")))
        XCTAssertTrue(feed.pageAccent)
        XCTAssertNil(source(.typed).playerPage)
    }

    func testTheRoutesOpenTheirPages() {
        XCTAssertEqual(LibraryArtistRoute.name(key: "k", name: "N").browserRoute, .artistName(key: "k", name: "N"))
        XCTAssertEqual(LibraryArtistRoute.publisher(feedGuid: "p", name: "N").browserRoute,
                       .artistPublisher(feedGuid: "p", name: "N"))
        XCTAssertEqual(PlayerReleaseRoute(feedGuid: "a", title: "T", group: .music).browserRoute,
                       .release(feedGuid: "a", title: "T"))
    }
}
