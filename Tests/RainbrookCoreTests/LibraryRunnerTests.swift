import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class LibraryRunnerTests: XCTestCase {
    func testSendFeedsResponseBackToLibraryModel() async throws {
        let body = Data(#"{"data":[{"feed_guid":"feed-1","feed_url":"https://example.org/rss","title":"First","copy_count":0,"created_at":0,"updated_at":0,"explicit":false},{"feed_guid":"feed-2","feed_url":"https://example.org/rss2","title":"Second","copy_count":0,"created_at":0,"updated_at":0,"explicit":false}],"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}"#.utf8)
        let http = LibraryHTTP(body: body, fails: false)
        let model = MusicIndexFFI.LibraryModel.withBaseUrl(baseUrl: "https://example.org")
        let runner = ListRunner(list: LibraryIO(model: model, save: { _ in }), http: http, clock: { 1000 })
        let result = try await read(runner)
        XCTAssertEqual(result.followedFeeds, ["feed-1", "feed-2"])
        XCTAssertEqual(result.followedFeedsByFollow.first?.feedGuids, ["feed-1", "feed-2"])
        XCTAssertEqual(result.followedFeedsByFollow.first?.key, "artist-key")
        XCTAssertEqual(result.followedFeedsState, .idle)
        let urls = await http.urls
        XCTAssertEqual(urls.map(\.path), ["/v1/feeds/by-name", "/v1/feeds/feed-1", "/v1/feeds/feed-2"])
    }

    func testTransportErrorFeedsNetworkFailedBackToLibraryModel() async throws {
        let http = LibraryHTTP(body: Data(), fails: true)
        let model = MusicIndexFFI.LibraryModel()
        let runner = ListRunner(list: LibraryIO(model: model, save: { _ in }), http: http, clock: { 1000 })
        let result = try await read(runner)
        guard case .failed = result.followedFeedsState else { return XCTFail("Expected a failed read.") }
        XCTAssertNil(result.followedFeedsReadAt)
        XCTAssertTrue(result.followedFeeds.isEmpty)
        let calls = await http.urls.count
        XCTAssertEqual(calls, 1)
    }

    func testRunnerWritesLibraryAndFollowEffectBytes() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = JSONFileStore<Data>(fileURL: folder.appendingPathComponent("library.json"), empty: Data())
        let follows = FollowFileStore(fileURL: folder.appendingPathComponent("follows.json"))
        let model = MusicIndexFFI.LibraryModel()
        let io = LibraryIO(model: model, save: { effect in
            switch effect {
            case .saveLibrary(let data): try store.writeBytes(data)
            case .saveFollows(let data): follows.saveBytes(data)
            default: XCTFail("Expected a save effect.")
            }
        })
        let runner = ListRunner(list: io, http: LibraryHTTP(body: Data(), fails: true))
        let track = LibraryTrack(group: .music, feedGuid: "f", trackGuid: "t", title: "Track", artist: "Artist",
                                 releaseTitle: "Release", typeWord: "Album", audioURL: URL(string: "https://example.org/t")!)
        await runner.send(.addTrack(track: track))
        await runner.send(.follow(follow: Follow(kind: .playlist, key: "p", name: "Playlist")))
        let libraryBytes = try XCTUnwrap(store.readBytes())
        let followBytes = await follows.load()
        let restored = MusicIndexFFI.LibraryModel()
        _ = try restored.update(event: .load(library: libraryBytes, follows: followBytes))
        XCTAssertEqual(restored.view(language: "en").singleTracks, [track])
        XCTAssertTrue(restored.isFollowed(kind: .playlist, key: "p"))
    }

    private func read(_ runner: ListRunner<LibraryIO>) async throws -> LibraryView {
        let views = await runner.views
        await runner.send(.follow(follow: Follow(kind: .artistName, key: "artist-key", name: "Artist")))
        await runner.send(.readFollowedFeeds(nowMs: 1000, unixSecs: 10, refresh: false))
        defer { Task { await runner.send(.closed) } }
        return try await withThrowingTaskGroup(of: LibraryView.self) { group in
            group.addTask {
                for await view in views {
                    if view.followedFeedsReadAt != nil { return view }
                    if case .failed = view.followedFeedsState { return view }
                }
                throw CancellationError()
            }
            group.addTask {
                try await Task.sleep(for: .seconds(3))
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            return try await group.next()!
        }
    }
}

private actor LibraryHTTP: MusicIndexHTTP {
    func post(_ url: URL, json: String) async throws -> (status: Int, retryAfter: String?, body: Data) {
        throw URLError(.unsupportedURL)
    }

    let body: Data
    let fails: Bool
    private(set) var urls: [URL] = []
    init(body: Data, fails: Bool) { self.body = body; self.fails = fails }
    func get(_ url: URL) async throws -> (status: Int, retryAfter: String?, body: Data) {
        urls.append(url)
        if fails { throw URLError(.notConnectedToInternet) }
        if url.path == "/v1/feeds/by-name" { return (200, nil, body) }
        let guid = url.lastPathComponent
        let feed = #"{"data":{"feed_guid":"\#(guid)","feed_url":"https://example.org/rss","title":"Release","copy_count":0,"created_at":0,"updated_at":0,"explicit":false,"tracks":[]},"pagination":{"has_more":false},"meta":{"api_version":"v1","node_pubkey":"test"}}"#
        return (200, nil, Data(feed.utf8))
    }
}
