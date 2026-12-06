import Foundation
import XCTest
@testable import RainbrookCore

final class DownloadQueueTests: XCTestCase {
    private func job(_ id: String, feed: String? = nil, host: String = "example.org") -> DownloadJob {
        DownloadJob(feedGuid: feed ?? id, trackGuid: id, audioURL: URL(string: "https://\(host)/\(id).mp3")!)
    }

    func testSequenceSkipsBusyReleasesAndLimitsRunningJobs() {
        let jobs = [job("a1", feed: "a"), job("a2", feed: "a"), job("b"), job("c"), job("d")]
        var queue = DownloadQueue()
        queue.enqueue(jobs)
        XCTAssertEqual(queue.start(now: 0), [jobs[0], jobs[2], jobs[3]])
        XCTAssertTrue(queue.start(now: 0).isEmpty)
        queue.enqueue([jobs[0], jobs[1]])
        queue.finished(trackGuid: "a1")
        XCTAssertNil(queue.state(trackGuid: "a1"))
        XCTAssertEqual(queue.start(now: 1), [jobs[1]])
        queue.finished(trackGuid: "b")
        XCTAssertEqual(queue.start(now: 2), [jobs[4]])
    }

    func testThreeFailuresAndExplicitRetry() {
        var queue = DownloadQueue()
        let first = job("a")
        queue.enqueue([first])
        for attempt in 1...3 {
            XCTAssertEqual(queue.start(now: 0), [first])
            queue.failed(trackGuid: first.id, rateLimitSeconds: nil, now: 0)
            XCTAssertEqual(queue.state(trackGuid: first.id), attempt == 3 ? .failed : .queued)
        }
        queue.enqueue([job("b")])
        XCTAssertEqual(queue.start(now: 0), [job("b")])
        queue.enqueue([first])
        XCTAssertEqual(queue.state(trackGuid: first.id), .queued)
        for _ in 0..<3 {
            XCTAssertEqual(queue.start(now: 0), [first])
            queue.failed(trackGuid: first.id, rateLimitSeconds: nil, now: 0)
        }
        XCTAssertEqual(queue.state(trackGuid: first.id), .failed)
    }

    func testRateLimitStopsHostAndFileDropsTheStop() throws {
        var queue = DownloadQueue()
        queue.enqueue([job("a")])
        _ = queue.start(now: 100)
        queue.failed(trackGuid: "a", rateLimitSeconds: 10, now: 100)
        queue.enqueue([job("b", host: "EXAMPLE.org"), job("c", host: "other.org")])
        // The stop times use the uptime clock, so the file does not keep them.
        let read = try JSONDecoder().decode(DownloadQueue.self, from: JSONEncoder().encode(queue))
        XCTAssertNil(read.nextStart(now: 105))
        XCTAssertEqual(read.state(trackGuid: "a"), .queued)
        XCTAssertEqual(queue.nextStart(now: 105), 110)
        XCTAssertEqual(queue.start(now: 105), [job("c", host: "other.org")])
        XCTAssertEqual(queue.start(now: 110), [job("a"), job("b", host: "EXAMPLE.org")])
        XCTAssertNil(queue.nextStart(now: 110))
    }

    func testRecoveryCancellationAndRoundTrip() throws {
        var queue = DownloadQueue()
        queue.enqueue([job("a"), job("b"), job("c"), job("d")])
        _ = queue.start(now: 0)
        queue.requeueRunning(except: ["b"])
        XCTAssertEqual(queue.state(trackGuid: "a"), .queued)
        XCTAssertEqual(queue.state(trackGuid: "b"), .running)
        XCTAssertEqual(queue.state(trackGuid: "c"), .queued)
        let data = try JSONEncoder().encode(queue)
        XCTAssertEqual(try JSONDecoder().decode(DownloadQueue.self, from: data), queue)
        queue.cancel(trackGuids: ["a", "b", "d"])
        XCTAssertEqual(queue.start(now: 0), [job("c")])
        for _ in 0..<3 {
            queue.failed(trackGuid: "c", rateLimitSeconds: nil, now: 0)
            _ = queue.start(now: 0)
        }
        queue.cancel(trackGuids: ["c", "unknown"])
        XCTAssertNil(queue.state(trackGuid: "c"))
        XCTAssertTrue(queue.start(now: 0).isEmpty)
    }

    func testDownloadDisplayPrecedenceAndWords() {
        XCTAssertNil(DownloadDisplay.track(hasFile: false, job: nil))
        XCTAssertEqual(DownloadDisplay.track(hasFile: true, job: nil), .downloaded)
        for hasFile in [false, true] {
            XCTAssertEqual(DownloadDisplay.track(hasFile: hasFile, job: .queued), .downloading)
            XCTAssertEqual(DownloadDisplay.track(hasFile: hasFile, job: .running), .downloading)
            XCTAssertEqual(DownloadDisplay.track(hasFile: hasFile, job: .failed), .failed)
        }
        XCTAssertNil(DownloadDisplay.release([]))
        XCTAssertNil(DownloadDisplay.release([nil, nil]))
        XCTAssertEqual(DownloadDisplay.release([.downloaded, .failed, .downloading]), .downloading)
        XCTAssertEqual(DownloadDisplay.release([.downloaded, .failed, nil]), .failed)
        XCTAssertEqual(DownloadDisplay.release([.downloaded, .downloaded]), .downloaded)
        XCTAssertEqual(DownloadDisplay.release([.downloaded, nil, .downloaded]), .partly(downloaded: 2, of: 3))
        XCTAssertEqual(DownloadDisplay.downloading.word, "Downloading")
        XCTAssertEqual(DownloadDisplay.downloaded.word, "Downloaded")
        XCTAssertEqual(DownloadDisplay.failed.word, "Download failed")
        XCTAssertEqual(DownloadDisplay.partly(downloaded: 2, of: 3).word, "2 of 3")
        XCTAssertEqual(DownloadDisplay.partly(downloaded: 2, of: 3).pageWord, "Partly downloaded")
        XCTAssertEqual(DownloadDisplay.failed.pageWord, "Download failed")
    }

    func testRetryAfterPreservesWholeSecondParsing() {
        for header in [nil, "", "bad", "1.5", "Wed, 21 Oct 2015 07:28:00 GMT", "999999999999999999999999"] {
            XCTAssertEqual(RetryAfter.seconds(header: header), 30)
        }
        XCTAssertEqual(RetryAfter.seconds(header: " 12 "), 12)
        XCTAssertEqual(RetryAfter.seconds(header: "-3"), 0)
        XCTAssertEqual(RetryAfter.seconds(header: "0"), 0)
    }
}
