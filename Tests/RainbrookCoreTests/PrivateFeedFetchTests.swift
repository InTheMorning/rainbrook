import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

actor PrivateFeedFakeHTTP: PrivateFeedHTTP {
    struct Request: Sendable {
        let url: URL
        let headers: [String: String]
    }
    enum Failure: Error { case offline }
    private var responses: [PrivateFeedHTTPResponse]
    private(set) var requests: [Request] = []

    init(_ responses: [PrivateFeedHTTPResponse]) { self.responses = responses }

    func get(_ url: URL, headers: [String: String]) async throws -> PrivateFeedHTTPResponse {
        requests.append(Request(url: url, headers: headers))
        guard !responses.isEmpty else { throw Failure.offline }
        return responses.removeFirst()
    }
}

@MainActor
final class PrivateFeedFetchTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 10000)

    func testConditionalRefreshAndOneHourLimitKeepTheStoredItem() async throws {
        let vector = try PrivateFeedVector.all()[0]
        let http = PrivateFeedFakeHTTP([
            PrivateFeedHTTPResponse(status: 200, etag: "tag", lastModified: "Monday", body: Data(vector.feed.utf8)),
            PrivateFeedHTTPResponse(status: 304)
        ])
        let fetcher = PrivateFeedFetcher(http: http)
        let added = try await fetcher.add(url: vector.url, now: now)
        let release = LibraryRelease(privateFeed: try XCTUnwrap(added.feed), source: added.source)
        let skipped = await fetcher.refresh(source: added.source, now: now.addingTimeInterval(3599))
        XCTAssertTrue(skipped.skipped)
        let refreshed = await fetcher.refresh(source: added.source, now: now.addingTimeInterval(3600))
        XCTAssertNil(refreshed.feed)
        XCTAssertNil(refreshed.error)
        XCTAssertEqual(refreshed.source.lastResult, .notModified)
        XCTAssertEqual(refreshed.source.etag, "tag")
        XCTAssertEqual(refreshed.source.lastModified, "Monday")
        let kept = release.applying(refreshed, downloadedTrackKeys: [])
        XCTAssertEqual(kept.tracks.map(\.trackGuid), release.tracks.map(\.trackGuid))
        XCTAssertEqual(kept.librarySource, .privateFeed(refreshed.source))
        let staleSource = await fetcher.refresh(source: added.source, now: now.addingTimeInterval(3601))
        XCTAssertTrue(staleSource.skipped)
        let requests = await http.requests
        XCTAssertEqual(requests.count, 2)
        XCTAssertEqual(requests[0].url.absoluteString, vector.url)
        XCTAssertEqual(requests[0].headers, [:])
        XCTAssertEqual(requests[1].headers, ["If-None-Match": "tag", "If-Modified-Since": "Monday"])
    }

    func testEveryErrorVectorAddsNoLibraryItem() async throws {
        for vector in try PrivateFeedVector.all() where vector.expected.error != nil {
            let http = PrivateFeedFakeHTTP([PrivateFeedHTTPResponse(status: 200, body: Data(vector.feed.utf8))])
            let fetcher = PrivateFeedFetcher(http: http)
            var contents = libraryFixture()
            do {
                let fetched = try await fetcher.add(url: vector.url, now: now)
                contents = libraryFixture(releases: [LibraryRelease(privateFeed: try XCTUnwrap(fetched.feed), source: fetched.source)])
                XCTFail(vector.name)
            } catch let error as PrivateFeedFetchError {
                let expected: PrivateFeedFetchError = switch vector.expected.error {
                case "no_medium": .noMedium
                case "no_audio_enclosure": .noAudioEnclosure
                default: .unreadable
                }
                XCTAssertEqual(error, expected, vector.name)
            }
            XCTAssertTrue(contents.releases.isEmpty)
        }
    }

    func testRejectsNonHTTPSAndMissingHostWithoutRequests() async throws {
        let http = PrivateFeedFakeHTTP([])
        let fetcher = PrivateFeedFetcher(http: http)
        for url in ["http://example.com/feed", "file:///feed", "https:feed", "bad URL"] {
            do {
                _ = try await fetcher.add(url: url, now: now)
                XCTFail(url)
            } catch let error as PrivateFeedFetchError {
                XCTAssertEqual(error, .unreadable)
            }
        }
        let requests = await http.requests
        XCTAssertTrue(requests.isEmpty)
    }

    func testInvalidUTF8StatusAndNetworkFailures() async throws {
        for (responses, expected) in [
            ([PrivateFeedHTTPResponse(status: 200, body: Data([0xff]))], PrivateFeedFetchError.unreadable),
            ([PrivateFeedHTTPResponse(status: 500)], .network),
            ([PrivateFeedHTTPResponse(status: 304)], .network),
            ([], .network)
        ] {
            let fetcher = PrivateFeedFetcher(http: PrivateFeedFakeHTTP(responses))
            do {
                _ = try await fetcher.add(url: "https://example.com/feed", now: now)
                XCTFail("Expected a fetch error")
            } catch let error as PrivateFeedFetchError {
                XCTAssertEqual(error, expected)
                XCTAssertFalse(error.text.isEmpty)
            }
        }
    }

    func testFailedRefreshKeepsStoredDataAndLimitsRetries() async throws {
        let feed = try PrivateFeedVector.parsed(0)
        let release = LibraryRelease(privateFeed: feed, source: PrivateFeedSource(url: feed.url))
        let http = PrivateFeedFakeHTTP([])
        let fetcher = PrivateFeedFetcher(http: http)
        let failed = await fetcher.refresh(source: PrivateFeedSource(url: feed.url, etag: "old"), now: now)
        XCTAssertEqual(failed.error, .network)
        XCTAssertEqual(failed.source.lastResult, .failed)
        XCTAssertEqual(failed.source.lastFetch, now)
        XCTAssertEqual(failed.source.etag, "old")
        let kept = release.applying(failed, downloadedTrackKeys: [])
        XCTAssertEqual(kept.title, release.title)
        XCTAssertEqual(kept.tracks.map(\.audioURL), release.tracks.map(\.audioURL))
        let skipped = await fetcher.refresh(source: failed.source, now: now.addingTimeInterval(1))
        XCTAssertTrue(skipped.skipped)
        let requests = await http.requests
        XCTAssertEqual(requests.count, 1)
    }

    func testSuccessfulRefreshReplacesValidatorsAndParseFailureKeepsItem() async throws {
        let vector = try PrivateFeedVector.all()[0]
        let http = PrivateFeedFakeHTTP([
            PrivateFeedHTTPResponse(status: 200, body: Data(vector.feed.utf8)),
            PrivateFeedHTTPResponse(status: 200, etag: "invalid", body: Data("not XML".utf8))
        ])
        let fetcher = PrivateFeedFetcher(http: http)
        let source = PrivateFeedSource(url: vector.url, etag: "old", lastModified: "old date")
        let changed = await fetcher.refresh(source: source, now: now)
        XCTAssertEqual(changed.source.lastResult, .changed)
        XCTAssertNil(changed.source.etag)
        XCTAssertNil(changed.source.lastModified)
        let release = LibraryRelease(privateFeed: try XCTUnwrap(changed.feed), source: changed.source)
        let failed = await fetcher.refresh(source: changed.source, now: now.addingTimeInterval(3600))
        XCTAssertEqual(failed.error, .unreadable)
        XCTAssertEqual(failed.source.lastResult, .failed)
        let kept = release.applying(failed, downloadedTrackKeys: [])
        XCTAssertEqual(kept.tracks.map(\.title), release.tracks.map(\.title))
    }
}
