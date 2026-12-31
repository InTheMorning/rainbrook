import Dispatch
import Foundation
import MusicIndexFFI
import XCTest
@testable import RainbrookCore

final class AudioCacheTestTransport: AudioTransport, @unchecked Sendable {
    final class Call: AudioLoadTask, @unchecked Sendable {
        let request: AudioLoadRequest
        let receive: @Sendable (AudioLoadEvent) -> Void
        var canceled = false
        var ended = false
        var answered = false
        var cursor: Int

        init(_ request: AudioLoadRequest, _ receive: @escaping @Sendable (AudioLoadEvent) -> Void) {
            self.request = request
            self.receive = receive
            cursor = request.start
        }

        func cancel() { canceled = true }
    }

    var calls: [Call] = []
    var transfers: [(url: URL, range: Range<Int>)] = []
    var onLoad: ((AudioLoadRequest) -> Void)?
    var pending: [Call] { calls.filter { !$0.canceled && !$0.ended } }

    func load(_ request: AudioLoadRequest, queue: DispatchQueue,
              receive: @escaping @Sendable (AudioLoadEvent) -> Void) -> any AudioLoadTask {
        dispatchPrecondition(condition: .onQueue(queue))
        let call = Call(request, receive)
        calls.append(call)
        onLoad?(request)
        return call
    }

    func respond(_ call: Call, length: Int, etag: String? = nil, lastModified: String? = nil,
                 type: String = "audio/mpeg", encoding: String? = nil) {
        let last = min(call.request.end ?? length - 1, length - 1)
        call.answered = true
        call.receive(.response(AudioLoadResponse(status: 206,
            contentRange: "bytes \(call.request.start)-\(last)/\(length)", contentType: type,
            contentEncoding: encoding, etag: etag, lastModified: lastModified)))
    }

    func bytes(_ call: Call, to end: Int, value: UInt8 = 42) {
        let range = call.cursor..<end
        guard !range.isEmpty else { return }
        call.cursor = end
        transfers.append((call.request.url, range))
        call.receive(.data(Data(repeating: value, count: range.count)))
    }

    func finish(_ call: Call, failed: Bool = false) {
        call.ended = true
        call.receive(.end(failed: failed))
    }

    func fill(length: Int, etag: String? = nil, value: UInt8 = 42) {
        for _ in 0..<30 {
            guard let call = pending.first else { return }
            if !call.answered { respond(call, length: length, etag: etag) }
            guard !call.canceled else { continue }
            bytes(call, to: min(call.request.end.map { $0 + 1 } ?? length, length), value: value)
            finish(call)
        }
        XCTFail("The loads did not finish.")
    }
}

final class AudioCacheTestRig {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let transport = AudioCacheTestTransport()
    let cache: AudioCache
    let first = URL(string: "https://audio.invalid/one.mp3")!
    let second = URL(string: "https://audio.invalid/two.m4a")!
    let server: AudioCacheServerCore

    init(limits: AudioCacheLimits = .init(total: 1024, fullItem: 512, earlyPart: 20, segment: 8,
                                         lowMark: 4, loadAhead: 16, keepBehind: 16),
         retryDelays: [TimeInterval] = [60]) {
        cache = AudioCache(folder: folder, transport: transport, limits: limits, retryDelays: retryDelays)
        server = AudioCacheServerCore(cache: cache, secret: "secret")
    }

    deinit {
        cache.queue.sync {}
        try? FileManager.default.removeItem(at: folder)
    }

    func drain() {
        for _ in 0..<12 { cache.queue.sync {} }
    }

    func file(_ name: String, url: URL? = nil) -> URL {
        folder.appendingPathComponent(CoverDiskCache.key(url ?? first)).appendingPathComponent(name)
    }
}

private final class DirectReasons: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String] = []
    var all: [String] { lock.withLock { values } }
    func add(_ value: String) { lock.withLock { values.append(value) } }
}

final class AudioCacheTests: XCTestCase {
    func testCompleteFileSurvivesCacheRestart() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 57) }
        let first = try XCTUnwrap(rig.cache.snapshot(of: rig.first))
        XCTAssertEqual(first.loaded, [0..<57])
        XCTAssertTrue(first.isComplete)
        XCTAssertEqual(rig.transport.transfers.map(\.range), [0..<16, 16..<57])
        XCTAssertEqual(try rig.cache.read(rig.first, generation: first.generation, range: 7..<19),
                       Data(repeating: 42, count: 12))

        let transport = AudioCacheTestTransport()
        let reopened = AudioCache(folder: rig.folder, transport: transport, limits: .init(segment: 8))
        reopened.use(current: rig.first)
        XCTAssertTrue(reopened.isFullyLoaded(rig.first))
        XCTAssertTrue(transport.calls.isEmpty)
    }

    /// A host sent 200 with the full file for a range that covers the file. The cache did not use it, and the seek bar
    /// stayed gray.
    func testFullFileAnswerFillsTheCache() throws {
        let rig = AudioCacheTestRig()
        let reasons = DirectReasons()
        rig.cache.onDirect = { reasons.add($0) }
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            call.receive(.response(AudioLoadResponse(status: 200, contentType: "audio/mpeg", contentLength: "12",
                                                     acceptRanges: "bytes")))
            rig.transport.bytes(call, to: 12)
            rig.transport.finish(call)
        }
        XCTAssertTrue(rig.cache.isFullyLoaded(rig.first))
        XCTAssertEqual(rig.transport.calls.count, 1)
        XCTAssertEqual(reasons.all, [])

        rig.cache.use(current: rig.second)
        rig.cache.queue.sync { rig.transport.calls[1].receive(.response(AudioLoadResponse(status: 200))) }
        XCTAssertEqual(reasons.all, ["status 200, type none"])
    }

    func testCompleteFileCanBeWrittenAndRemovedAfterStorage() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 57) }
        rig.cache.use(current: nil)
        let snapshot = try XCTUnwrap(rig.cache.snapshot(of: rig.first))
        let file = rig.folder.appendingPathComponent("download")
        try rig.cache.writeDownload(rig.first, generation: snapshot.generation, to: file)
        let store = DownloadStore(folder: rig.folder.appendingPathComponent("Downloads"))
        let job = DownloadJob(isExplicit: false, feedGuid: "feed", trackGuid: "track", audioUrl: rig.first.absoluteString,
                              candidates: TrackSources.candidates(audioURL: rig.first.absoluteString), source: 0, group: nil)
        let stored = try store.store(file, job: job)
        rig.cache.removeAfterDownload(rig.first)
        XCTAssertNil(rig.cache.snapshot(of: rig.first))
        XCTAssertFalse(FileManager.default.fileExists(atPath: rig.file("entry.json").path))
        XCTAssertEqual(store.file(trackGuid: "track"), stored)
        XCTAssertEqual(try Data(contentsOf: stored), Data(repeating: 42, count: 57))
    }

    func testDownloadPartCompletesTheSameFile() throws {
        let rig = AudioCacheTestRig()
        rig.cache.loadEarly(rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 57, etag: "first") }
        let part = rig.folder.appendingPathComponent("part")
        try Data(repeating: 43, count: 37).write(to: part)
        let request = AudioLoadRequest(url: rig.first, start: 20, end: 56)
        let changed = AudioLoadResponse(status: 206, contentRange: "bytes 20-56/57", etag: "second")
        XCTAssertEqual(rig.cache.addDownloadPart(part, request: request, response: changed), .differentFile)
        XCTAssertEqual(rig.cache.snapshot(of: rig.first)?.loaded, [0..<20])
        let same = AudioLoadResponse(status: 206, contentRange: "bytes 20-56/57", etag: "first")
        try Data(repeating: 43, count: 36).write(to: part)
        XCTAssertEqual(rig.cache.addDownloadPart(part, request: request, response: same), .invalid)
        XCTAssertEqual(rig.cache.snapshot(of: rig.first)?.loaded, [0..<20])
        try Data(repeating: 43, count: 37).write(to: part)
        XCTAssertEqual(rig.cache.addDownloadPart(part, request: request, response: same), .joined)
        let snapshot = try XCTUnwrap(rig.cache.snapshot(of: rig.first))
        XCTAssertTrue(snapshot.isComplete)
        let contents = try rig.cache.read(rig.first, generation: snapshot.generation, range: 0..<57)
        XCTAssertEqual(contents, Data(repeating: 42, count: 20) + Data(repeating: 43, count: 37))
    }

    func testDownloadRemovalWaitsUntilPlaybackEnds() {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 57) }
        rig.cache.removeAfterDownload(rig.first)
        XCTAssertTrue(rig.cache.isFullyLoaded(rig.first))
        rig.cache.use(current: nil)
        XCTAssertNil(rig.cache.snapshot(of: rig.first))
        XCTAssertFalse(FileManager.default.fileExists(atPath: rig.file("entry.json").path))
    }

    func testRestartRemovesAnEntryKeptForPlaybackAfterDownload() {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 57) }
        rig.cache.removeAfterDownload(rig.first)
        XCTAssertTrue(rig.cache.isFullyLoaded(rig.first))

        let reopened = AudioCache(folder: rig.folder, transport: AudioCacheTestTransport(), limits: .init(segment: 8))
        XCTAssertNil(reopened.snapshot(of: rig.first))
        XCTAssertFalse(FileManager.default.fileExists(atPath: rig.file("entry.json").path))
    }

    func testDownloadWaitStateFollowsTheCurrentItem() {
        let rig = AudioCacheTestRig()
        rig.cache.loadEarly(rig.first)
        XCTAssertTrue(rig.cache.downloadState(of: rig.first).mayWait)
        rig.cache.queue.sync { rig.transport.fill(length: 57) }
        XCTAssertFalse(rig.cache.downloadState(of: rig.first).mayWait)
        rig.cache.use(current: rig.first)
        XCTAssertTrue(rig.cache.downloadState(of: rig.first).mayWait)
        rig.cache.use(current: nil)
        XCTAssertFalse(rig.cache.downloadState(of: rig.first).mayWait)
    }

    func testSeekLoadsTheMissingPartFirst() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 80)
            rig.transport.bytes(call, to: 8)
        }
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        let connection = AudioCacheTestConnection()
        rig.cache.queue.sync {
            rig.server.opened(connection)
            rig.server.received(Data("GET \(path) HTTP/1.1\r\nRange: bytes=60-63\r\n\r\n".utf8), from: connection)
            XCTAssertTrue(rig.transport.calls[0].canceled)
            XCTAssertEqual(rig.transport.pending.first?.request.start, 60)
            rig.transport.fill(length: 80)
        }
        rig.drain()
        XCTAssertTrue(rig.cache.isFullyLoaded(rig.first))
        XCTAssertEqual(rig.transport.transfers.map(\.range), [0..<8, 60..<80, 8..<60])
        XCTAssertEqual(connection.body, Data(repeating: 42, count: 4))
    }

    func testNearbySeekKeepsTheRunningLoad() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 32)
            rig.transport.bytes(call, to: 4)
        }
        let connection = rig.request(try XCTUnwrap(rig.server.path(for: rig.first)), range: "bytes=12-14")
        rig.cache.queue.sync {
            XCTAssertEqual(rig.transport.calls.count, 1)
            XCTAssertFalse(rig.transport.calls[0].canceled)
            rig.transport.fill(length: 32)
        }
        rig.drain()
        XCTAssertEqual(connection.body.count, 3)
    }

    func testEarlyPrefixAndTailPlayOfflineThenPromote() throws {
        let rig = AudioCacheTestRig()
        rig.cache.loadEarly(rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 65) }
        XCTAssertEqual(rig.cache.snapshot(of: rig.first)?.loaded, [0..<20])
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        let offline = rig.request(path, range: "bytes=1-10")
        rig.drain()
        XCTAssertEqual(offline.body, Data(repeating: 42, count: 10))
        let tail = rig.request(path, range: "bytes=-5")
        rig.cache.queue.sync {
            XCTAssertEqual(rig.transport.pending.first?.request.start, 60)
            rig.transport.fill(length: 65)
        }
        rig.drain()
        XCTAssertEqual(tail.body.count, 5)
        XCTAssertEqual(rig.cache.snapshot(of: rig.first)?.loaded, [0..<20, 60..<65])
        rig.cache.use(current: rig.first)
        // The network is off after the change of the track, and the player makes new requests.
        rig.cache.queue.sync {
            let call = rig.transport.pending[0]
            rig.transport.finish(call, failed: true)
        }
        let promoted = rig.request(path, range: "bytes=0-19")
        rig.drain()
        XCTAssertEqual(promoted.body, Data(repeating: 42, count: 20))
        rig.cache.retry()
        rig.cache.queue.sync { rig.transport.fill(length: 65) }
        XCTAssertTrue(rig.cache.isFullyLoaded(rig.first))
        XCTAssertEqual(rig.transport.transfers.map(\.range), [0..<16, 16..<20, 60..<65, 20..<60])
    }

    func testEarlyChangeCancelsAndPromotionKeepsLoad() {
        let rig = AudioCacheTestRig()
        rig.cache.loadEarly(rig.first)
        rig.cache.loadEarly(rig.second)
        rig.cache.use(current: rig.second)
        rig.cache.queue.sync {
            XCTAssertEqual(rig.transport.calls.map(\.request.url), [rig.first, rig.second])
            XCTAssertTrue(rig.transport.calls[0].canceled)
            XCTAssertFalse(rig.transport.calls[1].canceled)
            rig.transport.fill(length: 40)
        }
        XCTAssertTrue(rig.cache.isFullyLoaded(rig.second))
        rig.cache.use(current: rig.first)
        rig.cache.use(current: nil)
        rig.cache.queue.sync { XCTAssertTrue(rig.transport.calls.last?.canceled == true) }
    }

    func testFailureWaitsAndRetryResumesFromTheMissingByte() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        let connection = rig.request(try XCTUnwrap(rig.server.path(for: rig.first)))
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 32)
            rig.transport.bytes(call, to: 9)
            rig.transport.finish(call, failed: true)
            XCTAssertTrue(rig.transport.pending.isEmpty)
        }
        rig.drain()
        XCTAssertEqual(connection.body.count, 9)
        XCTAssertNil(connection.closedWithError)
        rig.cache.retry()
        rig.cache.queue.sync {
            XCTAssertEqual(rig.transport.pending.first?.request.start, 9)
            rig.transport.fill(length: 32)
        }
        rig.drain()
        XCTAssertEqual(connection.body.count, 32)
        XCTAssertEqual(connection.closedWithError, false)
    }

    func testNewestMissingRequestBypassesRetryDelay() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 40)
            rig.transport.bytes(call, to: 8)
            rig.transport.finish(call, failed: true)
        }
        _ = rig.request(try XCTUnwrap(rig.server.path(for: rig.first)), range: "bytes=24-")
        rig.cache.queue.sync {
            XCTAssertEqual(rig.transport.pending.first?.request.start, 24)
            rig.transport.fill(length: 40)
        }
        XCTAssertTrue(rig.cache.isFullyLoaded(rig.first))
    }

    func testRetryTimerRestartsTheLoad() {
        let rig = AudioCacheTestRig(retryDelays: [0.01])
        let resumed = expectation(description: "The retry timer restarts the load.")
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 32)
            rig.transport.bytes(call, to: 8)
            rig.transport.finish(call, failed: true)
            XCTAssertTrue(rig.transport.pending.isEmpty)
            rig.transport.onLoad = { request in
                XCTAssertEqual(request.start, 8)
                resumed.fulfill()
            }
        }
        wait(for: [resumed], timeout: 1)
    }

    func testIndexRecordsEachMiBAndTheLastBytesOnCancel() throws {
        let rig = AudioCacheTestRig(limits: .init())
        rig.cache.use(current: rig.first)
        try rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 20 << 20)
            rig.transport.bytes(call, to: (1 << 20) + 17)
            let index = try JSONDecoder().decode(AudioCacheFiles.Index.self,
                                                 from: Data(contentsOf: rig.file("entry.json")))
            XCTAssertEqual(index.loaded, [0..<(1 << 20)])
        }
        rig.cache.use(current: nil)
        try rig.cache.queue.sync {
            let index = try JSONDecoder().decode(AudioCacheFiles.Index.self,
                                                 from: Data(contentsOf: rig.file("entry.json")))
            XCTAssertEqual(index.loaded, [0..<((1 << 20) + 17)])
        }
    }

    func testLimitEvictsTheOldestUnprotectedItem() {
        let rig = AudioCacheTestRig(limits: .init(total: 25, earlyPart: 8, segment: 4, loadAhead: 8))
        let third = URL(string: "https://audio.invalid/three.mp3")!
        let fourth = URL(string: "https://audio.invalid/four.mp3")!
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 8) }
        rig.cache.use(current: rig.second)
        rig.cache.queue.sync { rig.transport.fill(length: 8) }
        rig.cache.use(current: third)
        rig.cache.queue.sync { rig.transport.fill(length: 8) }
        rig.cache.loadEarly(fourth)
        rig.cache.queue.sync { rig.transport.fill(length: 8) }
        XCTAssertNil(rig.cache.snapshot(of: rig.first))
        for url in [rig.second, third, fourth] { XCTAssertTrue(rig.cache.isFullyLoaded(url)) }
        XCTAssertFalse(FileManager.default.fileExists(atPath: rig.file("entry.json").path))
    }

    func testLargeItemUsesWatermarksAndKeepsSegmentZero() throws {
        let limits = AudioCacheLimits(total: 2048, fullItem: 32, earlyPart: 4, segment: 4, lowMark: 4,
                                      loadAhead: 16, keepBehind: 8)
        let rig = AudioCacheTestRig(limits: limits)
        rig.cache.use(current: rig.first)
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        let connection = rig.request(path, range: "bytes=0-", hold: true)
        rig.cache.queue.sync {
            rig.transport.fill(length: 100)
            XCTAssertEqual(rig.transport.calls.map(\.request.end), [15])
        }
        rig.drain()
        rig.acknowledge(connection)
        rig.drain()
        XCTAssertEqual(connection.body.count, 16)
        rig.cache.queue.sync { XCTAssertTrue(rig.transport.pending.isEmpty) }
        rig.acknowledge(connection)
        rig.cache.queue.sync {
            XCTAssertEqual(rig.transport.pending.first?.request.start, 16)
            XCTAssertEqual(rig.transport.pending.first?.request.end, 31)
            rig.transport.fill(length: 100)
        }
        rig.drain()
        rig.acknowledge(connection)
        rig.cache.queue.sync {
            XCTAssertEqual(rig.transport.pending.first?.request.start, 32)
            XCTAssertEqual(rig.transport.pending.first?.request.end, 47)
            rig.server.closed(connection)
        }
        XCTAssertEqual(rig.cache.snapshot(of: rig.first)?.loaded, [0..<4, 20..<32])
        XCTAssertTrue(FileManager.default.fileExists(atPath: rig.file("0.segment").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: rig.file("1.segment").path))
        rig.cache.queue.sync { XCTAssertTrue(rig.transport.pending.isEmpty) }
    }

    func testLargeEarlyItemHasItsFirstPart() throws {
        let limits = AudioCacheLimits(total: 2048, fullItem: 32, earlyPart: 10, segment: 4, lowMark: 4,
                                      loadAhead: 16, keepBehind: 8)
        let rig = AudioCacheTestRig(limits: limits)
        rig.cache.loadEarly(rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 100) }
        XCTAssertEqual(rig.cache.snapshot(of: rig.first)?.loaded, [0..<10])
        _ = rig.request(try XCTUnwrap(rig.server.path(for: rig.first)), range: "bytes=0-")
        rig.drain()
        rig.cache.queue.sync { XCTAssertTrue(rig.transport.pending.isEmpty) }
        XCTAssertEqual(rig.transport.transfers.map(\.range), [0..<10])
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { XCTAssertEqual(rig.transport.pending.first?.request.start, 10) }
    }

    func testLargeEarlyItemLoadsTheIndexAfterANewerRequest() throws {
        let limits = AudioCacheLimits(total: 2048, fullItem: 32, earlyPart: 10, segment: 4, lowMark: 4,
                                      loadAhead: 16, keepBehind: 8)
        let rig = AudioCacheTestRig(limits: limits)
        rig.cache.loadEarly(rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 100) }
        let path = try XCTUnwrap(rig.server.path(for: rig.first))
        let index = rig.request(path, range: "bytes=95-")
        rig.cache.queue.sync { XCTAssertEqual(rig.transport.pending.first?.request.start, 95) }
        _ = rig.request(path, range: "bytes=0-")
        rig.cache.queue.sync { rig.transport.fill(length: 100) }
        rig.drain()
        XCTAssertEqual(index.body.count, 5)
        XCTAssertEqual(rig.transport.transfers.map(\.range), [0..<10, 95..<100])
    }

    func testShorterFileStartsAgainFromTheFirstByte() throws {
        let rig = AudioCacheTestRig()
        let change = expectation(description: "The cache reports the changed file.")
        rig.cache.onFileChanged = { _ in change.fulfill() }
        rig.cache.use(current: rig.first)
        let connection = rig.request(try XCTUnwrap(rig.server.path(for: rig.first)))
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 40)
            rig.transport.bytes(call, to: 16, value: 1)
            rig.transport.finish(call)
            let next = rig.transport.pending[0]
            XCTAssertEqual(next.request.start, 16)
            next.receive(.response(AudioLoadResponse(status: 416, contentRange: "bytes */8")))
            XCTAssertEqual(rig.transport.pending.first?.request.start, 0)
            rig.transport.fill(length: 8, value: 2)
        }
        wait(for: [change], timeout: 1)
        rig.drain()
        XCTAssertEqual(connection.closedWithError, true)
        let snapshot = try XCTUnwrap(rig.cache.snapshot(of: rig.first))
        XCTAssertEqual(try rig.cache.read(rig.first, generation: snapshot.generation, range: 0..<8),
                       Data(repeating: 2, count: 8))
    }

    func testDownloadOfADifferentFileRemovesTheOldParts() throws {
        let rig = AudioCacheTestRig()
        let change = expectation(description: "The cache reports the changed file.")
        rig.cache.onFileChanged = { _ in change.fulfill() }
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync {
            let call = rig.transport.calls[0]
            rig.transport.respond(call, length: 40, etag: "old")
            rig.transport.bytes(call, to: 16)
        }
        rig.cache.use(current: nil)
        rig.drain()
        let part = rig.folder.appendingPathComponent("part")
        try Data(repeating: 2, count: 24).write(to: part)
        let result = rig.cache.addDownloadPart(part, request: .init(url: rig.first, start: 16, end: 39),
            response: .init(status: 206, contentRange: "bytes 16-39/40", etag: "new"))
        XCTAssertEqual(result, .differentFile)
        XCTAssertNil(rig.cache.snapshot(of: rig.first))
        wait(for: [change], timeout: 1)
    }

    func testMissingSegmentReloadsAndReadErrorsDoNotEscapeToTheServer() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 36) }
        let generation = try XCTUnwrap(rig.cache.snapshot(of: rig.first)).generation
        try FileManager.default.removeItem(at: rig.file("1.segment"))
        XCTAssertThrowsError(try rig.cache.read(rig.first, generation: generation, range: 7..<12))
        XCTAssertEqual(rig.cache.snapshot(of: rig.first)?.loaded, [0..<8, 16..<36])
        rig.cache.queue.sync {
            XCTAssertEqual(rig.transport.pending.first?.request.start, 8)
            rig.transport.fill(length: 36)
        }
        XCTAssertTrue(rig.cache.isFullyLoaded(rig.first))
    }

    func testShortSegmentAndWrongAddressAreRejectedOnRestore() throws {
        let rig = AudioCacheTestRig()
        rig.cache.use(current: rig.first)
        rig.cache.queue.sync { rig.transport.fill(length: 36) }
        let handle = try FileHandle(forWritingTo: rig.file("1.segment"))
        try handle.truncate(atOffset: 3)
        try handle.close()
        let other = rig.file("entry.json", url: rig.second).deletingLastPathComponent()
        try FileManager.default.copyItem(at: rig.file("entry.json").deletingLastPathComponent(), to: other)
        let transport = AudioCacheTestTransport()
        let cache = AudioCache(folder: rig.folder, transport: transport, limits: .init(segment: 8))
        XCTAssertEqual(cache.snapshot(of: rig.first)?.loaded, [0..<11, 16..<36])
        XCTAssertNil(cache.snapshot(of: rig.second))
        cache.use(current: rig.first)
        cache.queue.sync {
            XCTAssertEqual(transport.pending.first?.request.start, 11)
            transport.fill(length: 36)
        }
        XCTAssertTrue(cache.isFullyLoaded(rig.first))
    }
}
