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
    func testRunnerForwardsTheRequestAndResponse() async throws {
        let vector = try PrivateFeedVector.all()[0]
        let http = PrivateFeedFakeHTTP([.init(status: 200, etag: "new-tag", lastModified: "new-date",
                                             body: Data(vector.feed.utf8))])
        let runner = PrivateFeedHTTPRunner(http: http)
        let request = PrivateFeedRequest(url: vector.url,
                                        headers: [.init(name: "If-None-Match", value: "old-tag")],
                                        adding: true, source: PrivateFeedSource(url: vector.url))
        let response = PrivateFeedResponse.http(status: 200, etag: "new-tag", lastModified: "new-date",
                                               body: Data(vector.feed.utf8))
        let expected = privateFeedFinish(request: request, response: response)
        let actual = await runner.run(.request(request: request))
        XCTAssertEqual(actual, expected)
        let requests = await http.requests
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.url.absoluteString, vector.url)
        XCTAssertEqual(requests.first?.headers, ["If-None-Match": "old-tag"])
    }

    func testDoneStepMakesNoRequest() async {
        let http = PrivateFeedFakeHTTP([])
        let runner = PrivateFeedHTTPRunner(http: http)
        let outcome = PrivateFeedOutcome(source: PrivateFeedSource(url: "https://example.org/feed"),
                                         feed: nil, error: nil, skipped: true)
        let actual = await runner.run(.done(outcome: outcome))
        XCTAssertEqual(actual, outcome)
        let requests = await http.requests
        XCTAssertTrue(requests.isEmpty)
    }

    func testNetworkFailureReturnsTheBindingOutcome() async {
        let runner = PrivateFeedHTTPRunner(http: PrivateFeedFakeHTTP([]))
        let request = PrivateFeedRequest(url: "https://example.org/feed", headers: [], adding: true,
                                        source: PrivateFeedSource(url: "https://example.org/feed"))
        let actual = await runner.run(.request(request: request))
        XCTAssertEqual(actual, privateFeedFinish(request: request, response: .networkFailed))
        XCTAssertEqual(actual.error, .network)
    }

    func testABadStatusHasItsOwnError() async {
        let runner = PrivateFeedHTTPRunner(http: PrivateFeedFakeHTTP([.init(status: 404)]))
        let request = PrivateFeedRequest(url: "https://example.org/feed", headers: [], adding: true,
                                        source: PrivateFeedSource(url: "https://example.org/feed"))
        let actual = await runner.run(.request(request: request))
        XCTAssertEqual(actual.error, .status)
    }
}
