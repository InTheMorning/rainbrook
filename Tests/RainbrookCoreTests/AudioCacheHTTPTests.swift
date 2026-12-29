import Foundation
import XCTest
@testable import RainbrookCore

final class AudioCacheTestConnection: AudioCacheConnection {
    var blocks: [Data] = []
    var closedWithError: Bool?
    var completion: (@Sendable (Bool) -> Void)?
    let hold: Bool

    init(hold: Bool = false) { self.hold = hold }

    var header: String { blocks.first.map { String(decoding: $0, as: UTF8.self) } ?? "" }
    var body: Data { blocks.dropFirst().reduce(into: Data()) { $0.append($1) } }

    func send(_ data: Data, completion: @escaping @Sendable (Bool) -> Void) {
        XCTAssertNil(self.completion)
        blocks.append(data)
        if hold { self.completion = completion } else { completion(true) }
    }

    func close(afterError: Bool) { closedWithError = afterError }
}

extension AudioCacheTestRig {
    func request(_ path: String, method: String = "GET", range: String? = nil,
                 hold: Bool = false) -> AudioCacheTestConnection {
        let connection = AudioCacheTestConnection(hold: hold)
        cache.queue.sync {
            server.opened(connection)
            let field = range.map { "Range: \($0)\r\n" } ?? ""
            let text = "\(method) \(path) HTTP/1.1\r\n\(field)\r\n"
            server.received(Data(text.utf8), from: connection)
        }
        return connection
    }

    func acknowledge(_ connection: AudioCacheTestConnection, success: Bool = true) {
        cache.queue.sync {
            let completion = connection.completion
            connection.completion = nil
            completion?(success)
        }
    }
}

final class AudioCacheHTTPTests: XCTestCase {
    func testAcceptsOnlyEligibleSourceURLs() {
        for address in ["http://audio.invalid/a", "https://audio.invalid/a.M4A?path=.mp4"] {
            XCTAssertTrue(AudioCache.accepts(URL(string: address)!))
        }
        for address in ["file:///a.mp3", "ftp://audio.invalid/a", "m3u8", "m3u", "pls", "mp4", "M4V", "mov", "webm"] {
            let url = URL(string: address.contains(":") ? address : "https://audio.invalid/a.\(address)")!
            XCTAssertFalse(AudioCache.accepts(url))
        }
    }

    func testParserAnswersRangeHeadAndInvalidPaths() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 32) }
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        XCTAssertTrue(path.hasPrefix("/secret/\(CoverDiskCache.key(rig.first))/"))
        XCTAssertTrue(path.hasSuffix("/audio.mp3"))

        let whole = rig.request(path)
        let head = rig.request(path, method: "HEAD", range: "bytes=5-")
        let suffix = rig.request(path, range: "bytes=-5")
        let clamped = rig.request(path, range: "bytes=30-9223372036854775807")
        let missing = rig.request(path, range: "bytes=32-")
        let badRange = rig.request(path, range: "bytes=2-1")
        let multiple = rig.request(path, range: "bytes=0-1,3-4")
        let wrongPath = rig.request(path + "?x")
        let wrongSecret = rig.request(path.replacingOccurrences(of: "/secret/", with: "/wrong/"))
        let wrongMethod = rig.request(path, method: "POST")
        rig.drain()
        XCTAssertTrue(whole.header.hasPrefix("HTTP/1.1 200 OK\r\n"))
        XCTAssertTrue(whole.header.contains("Content-Type: audio/mpeg\r\n"))
        XCTAssertTrue(whole.header.contains("Content-Length: 32\r\n"))
        XCTAssertTrue(whole.header.contains("Accept-Ranges: bytes\r\n"))
        XCTAssertTrue(whole.header.contains("Connection: close\r\n"))
        XCTAssertEqual(whole.body.count, 32)
        XCTAssertTrue(head.header.hasPrefix("HTTP/1.1 206 "))
        XCTAssertTrue(head.header.contains("Content-Range: bytes 5-31/32\r\n"))
        XCTAssertTrue(head.header.contains("Content-Length: 27\r\n"))
        XCTAssertTrue(head.body.isEmpty)
        XCTAssertTrue(suffix.header.contains("Content-Range: bytes 27-31/32\r\n"))
        XCTAssertEqual(suffix.body.count, 5)
        XCTAssertTrue(clamped.header.contains("Content-Range: bytes 30-31/32\r\n"))
        XCTAssertEqual(clamped.body.count, 2)
        for connection in [missing, badRange, multiple] {
            XCTAssertTrue(connection.header.hasPrefix("HTTP/1.1 416 "))
            XCTAssertTrue(connection.header.contains("Content-Range: bytes */32\r\n"))
        }
        for connection in [wrongPath, wrongSecret] { XCTAssertTrue(connection.header.hasPrefix("HTTP/1.1 404 ")) }
        XCTAssertTrue(wrongMethod.header.hasPrefix("HTTP/1.1 405 "))
    }

    func testFragmentedHeaderAndHeaderLimit() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        let fragmented = AudioCacheTestConnection()
        let oversized = AudioCacheTestConnection()
        rig.cache.queue.sync {
            rig.server.opened(fragmented)
            for part in ["GET \(path) HTTP/1.1\r\nran", "ge: bytes=4-", "7\r\n\r", "\n"] {
                XCTAssertTrue(fragmented.blocks.isEmpty)
                rig.server.received(Data(part.utf8), from: fragmented)
            }
            rig.transport.fill(length: 16)
            rig.server.opened(oversized)
            let prefix = "GET \(path) HTTP/1.1\r\nX-Test: "
            let value = String(repeating: "a", count: (16 << 10) - prefix.utf8.count)
            rig.server.received(Data((prefix + value).utf8), from: oversized)
            XCTAssertNil(oversized.closedWithError)
            rig.server.received(Data("\r\n\r\n".utf8), from: oversized)
        }
        rig.drain()
        XCTAssertTrue(fragmented.header.contains("Content-Range: bytes 4-7/16\r\n"))
        XCTAssertEqual(fragmented.body.count, 4)
        XCTAssertEqual(oversized.closedWithError, true)
        XCTAssertTrue(oversized.blocks.isEmpty)
    }

    func testBodyWaitsForEachSendCompletion() throws {
        let rig = AudioCacheTestRig(limits: .init(segment: 64 << 10))
        rig.cache.use(current: rig.first)
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        let connection = rig.request(path, hold: true)
        rig.cache.queue.sync {
            XCTAssertTrue(connection.blocks.isEmpty)
            rig.transport.fill(length: 150_000)
        }
        rig.drain()
        XCTAssertEqual(connection.blocks.count, 1)
        for count in [65536, 65536, 18928] {
            let previous = connection.blocks.count
            rig.acknowledge(connection)
            rig.drain()
            XCTAssertEqual(connection.blocks.count, previous + 1)
            XCTAssertEqual(connection.blocks.last?.count, count)
            XCTAssertNil(connection.closedWithError)
        }
        rig.acknowledge(connection)
        rig.drain()
        XCTAssertEqual(connection.closedWithError, false)
    }

    func testUnsupportedAnswersAndFailedFirstLoadRedirect() throws {
        let answers: [AudioLoadResponse?] = [
            AudioLoadResponse(status: 200), AudioLoadResponse(status: 404),
            // The limits of the rig ask for the first 16 bytes.
            AudioLoadResponse(status: 200, contentLength: "16"),
            AudioLoadResponse(status: 200, contentLength: "17", acceptRanges: "bytes"),
            AudioLoadResponse(status: 200, contentType: "text/html", contentLength: "16", acceptRanges: "bytes"),
            AudioLoadResponse(status: 206, contentRange: "bytes 0-15/32", contentType: "video/mp4"),
            AudioLoadResponse(status: 206, contentRange: "bytes 0-15/32", contentType: "text/html"),
            AudioLoadResponse(status: 206, contentRange: "bytes 0-15/32", contentType: "application/vnd.apple.mpegurl"),
            AudioLoadResponse(status: 206, contentRange: "bytes 0-15/32", contentEncoding: "gzip"),
            AudioLoadResponse(status: 206, contentRange: "bytes 1-15/32"),
            AudioLoadResponse(status: 206, contentRange: "bytes 0-15/*"),
            nil
        ]
        for answer in answers {
            let rig = AudioCacheTestRig()
            rig.cache.use(current: rig.first)
            let path = try XCTUnwrap(rig.server.path(for: rig.first))
            let connection = rig.request(path)
            rig.cache.queue.sync {
                let call = rig.transport.calls[0]
                if let answer { call.receive(.response(answer)) } else { rig.transport.finish(call, failed: true) }
            }
            rig.drain()
            XCTAssertTrue(connection.header.hasPrefix("HTTP/1.1 307 "))
            XCTAssertTrue(connection.header.contains("Location: \(rig.first.absoluteString)\r\n"))
            XCTAssertEqual(connection.closedWithError, false)
            XCTAssertNil(rig.server.path(for: rig.first))
            rig.cache.use(current: rig.first)
            XCTAssertNil(rig.server.path(for: rig.first))
            rig.cache.use(current: nil)
            rig.cache.use(current: rig.first)
            XCTAssertNotEqual(rig.server.path(for: rig.first), path)
        }
    }

    func testDiskWriteFailureRedirects() throws {
        let rig = AudioCacheTestRig()
        try Data([0]).write(to: rig.folder)
        rig.cache.use(current: rig.first)
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        let connection = rig.request(path)
        rig.cache.queue.sync { rig.transport.fill(length: 32) }
        rig.drain()
        XCTAssertTrue(connection.header.hasPrefix("HTTP/1.1 307 "))
        XCTAssertNil(rig.cache.snapshot(of: rig.first))
    }

    func testDiskWriteFailureAfterTheHeaderClosesWithAnError() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        let connection = rig.request(try XCTUnwrap(rig.server.path(for: rig.first)))
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 32)
            rig.transport.bytes(call, to: 8)
        }
        rig.drain()
        XCTAssertTrue(connection.header.hasPrefix("HTTP/1.1 200 "))
        XCTAssertEqual(connection.body.count, 8)
        try FileManager.default.createDirectory(at: rig.file("1.segment"), withIntermediateDirectories: false)
        rig.cache.queue.sync { rig.transport.fill(length: 32) }
        rig.drain()
        XCTAssertEqual(connection.closedWithError, true)
        XCTAssertEqual(connection.body.count, 8)
        XCTAssertFalse(FileManager.default.fileExists(atPath: rig.file("0.segment").path))
    }

    func testDifferentFileClosesOldPathAndKeepsOnlyNewBytes() throws {
        let rig = AudioCacheTestRig()
        let change = expectation(description: "The cache reports the changed file.")
        let url = rig.first
        rig.cache.onFileChanged = {
            XCTAssertEqual($0, url)
            change.fulfill()
        }
        rig.cache.use(current: rig.first)
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        let connection = rig.request(path)
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 32, etag: "old")
            rig.transport.bytes(call, to: 8, value: 1)
            rig.transport.finish(call, failed: true)
        }
        rig.drain()
        XCTAssertEqual(connection.body, Data(repeating: 1, count: 8))
        rig.cache.retry()
        rig.cache.queue.sync { rig.transport.fill(length: 32, etag: "new", value: 2) }
        wait(for: [change], timeout: 1)
        let stale = rig.request(path)
        let freshPath = try XCTUnwrap(rig.server.path(for: rig.first))
        let fresh = rig.request(freshPath)
        rig.drain()
        XCTAssertEqual(connection.body, Data(repeating: 1, count: 8))
        XCTAssertEqual(connection.closedWithError, true)
        XCTAssertTrue(stale.header.hasPrefix("HTTP/1.1 404 "))
        XCTAssertNotEqual(freshPath, path)
        XCTAssertEqual(fresh.body, Data(repeating: 2, count: 32))
    }

    func testSecondFileChangeInOneUseMakesTheEntryDirect() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        try rig.cache.queue.sync {
            let first = rig.transport.calls[0]
            rig.transport.respond(first, length: 32, etag: "same", lastModified: "first")
            rig.transport.bytes(first, to: 16)
            rig.transport.finish(first)
            let second = rig.transport.pending[0]
            rig.transport.respond(second, length: 32, lastModified: "second")
            rig.transport.bytes(second, to: 20)
            let third = try XCTUnwrap(rig.transport.pending.first)
            rig.transport.respond(third, length: 33, lastModified: "second")
        }
        XCTAssertNil(rig.server.path(for: rig.first))
        XCTAssertNil(rig.cache.snapshot(of: rig.first))
        XCTAssertFalse(FileManager.default.fileExists(atPath: rig.file("entry.json").path))
    }
}
