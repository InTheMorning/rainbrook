import Foundation
import XCTest
@testable import RainbrookCore

final class CoverStoreTests: XCTestCase {
    private let url = URL(string: "https://example.com/cover")!
    private let image = Data([1, 2, 3])
    private let epoch = Date(timeIntervalSince1970: 1_700_000_000)

    private func folder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    private func store(_ folder: URL, _ http: CoverTestHTTP, maximumLoads: Int = 6,
                       now: @escaping @Sendable () -> Date = { Date() }) -> CoverStore {
        CoverStore(disk: CoverDiskCache(folder: folder), http: http, maximumLoads: maximumLoads,
                   isImage: { $0.first == 1 }, now: now)
    }

    func testDiskSurvivesASecondStoreWithNoCacheControl() async throws {
        let folder = try folder()
        let http = CoverTestHTTP()
        let first = store(folder, http)
        let request = Task { [url] in await first.file(for: url, use: .view) }
        await http.waitForRequests(1)
        await http.complete(0, .init(status: 200, body: image))
        let downloaded = await request.value
        XCTAssertEqual(downloaded?.data, image)
        XCTAssertEqual(downloaded?.cameFromDisk, false)
        let second = store(folder, http)
        let cached = await second.file(for: url, use: .view)
        XCTAssertEqual(cached?.data, image)
        XCTAssertEqual(cached?.cameFromDisk, true)
        let count = await http.count
        XCTAssertEqual(count, 1)
        if let cached { await second.remove(cached, for: url) }
        var disk = CoverDiskCache(folder: folder)
        XCTAssertNil(disk.read(url))
    }

    func testNoStoreDirectivesLeaveNoDiskEntry() async throws {
        for directive in ["no-store", "No-Store, private", "public, NO-STORE"] {
            let folder = try folder()
            let http = CoverTestHTTP()
            let store = store(folder, http)
            let request = Task { [url] in await store.file(for: url, use: .view) }
            await http.waitForRequests(1)
            await http.complete(0, .init(status: 200, cacheControl: directive, body: image))
            let result = await request.value
            XCTAssertEqual(result?.data, image)
            var disk = CoverDiskCache(folder: folder)
            XCTAssertNil(disk.read(url))
        }
    }

    func testFailuresAndInvalidImagesAreNotCachedAndCanRetry() async throws {
        let folder = try folder()
        let http = CoverTestHTTP()
        let store = store(folder, http)
        let responses = [CoverHTTPResponse(status: 500, body: image),
                         CoverHTTPResponse(status: 200, body: Data([9])),
                         CoverHTTPResponse(status: 200, body: Data(repeating: 1, count: ArtworkPolicy.urlMaximumBytes + 1))]
        for (index, response) in responses.enumerated() {
            let request = Task { [url] in await store.file(for: url, use: .view) }
            await http.waitForRequests(index + 1)
            await http.complete(index, response)
            let result = await request.value
            XCTAssertNil(result)
            var disk = CoverDiskCache(folder: folder)
            XCTAssertNil(disk.read(url))
        }
        let failure = Task { [url] in await store.file(for: url, use: .view) }
        await http.waitForRequests(4)
        await http.fail(3)
        let failed = await failure.value
        XCTAssertNil(failed)
        let retry = Task { [url] in await store.file(for: url, use: .view) }
        await http.waitForRequests(5)
        await http.complete(4, .init(status: 200, body: image))
        let result = await retry.value
        XCTAssertEqual(result?.data, image)
    }

    func testViewAndPlaybackShareOneRequest() async throws {
        for use in [CoverStore.Use.view, .playback] {
            let http = CoverTestHTTP()
            let store = store(try folder(), http)
            let first = Task { [url] in await store.file(for: url, use: .view) }
            await http.waitForRequests(1)
            let second = Task { [url] in await store.file(for: url, use: use) }
            while await store.sharedRequests == 0 { await Task.yield() }
            await http.complete(0, .init(status: 200, body: image))
            let results = await [first.value, second.value]
            XCTAssertEqual(results.map { $0?.data }, [image, image])
            let count = await http.count
            XCTAssertEqual(count, 1)
        }
    }

    func testCanceledViewsReturnNilAndTheDownloadStoresTheCover() async throws {
        let http = CoverTestHTTP()
        let folder = try folder()
        let store = store(folder, http, maximumLoads: 1)
        let first = Task { [url] in await store.file(for: url, use: .view) }
        await http.waitForRequests(1)
        let second = Task { [url] in await store.file(for: url, use: .view) }
        while await store.sharedRequests == 0 { await Task.yield() }
        first.cancel()
        let firstResult = await first.value
        XCTAssertNil(firstResult)
        let canceledBeforeLast = await http.canceled
        XCTAssertTrue(canceledBeforeLast.isEmpty)
        second.cancel()
        let secondResult = await second.value
        XCTAssertNil(secondResult)
        let nextURL = url.appendingPathComponent("next")
        let next = Task { await store.file(for: nextURL, use: .view) }
        await http.complete(0, .init(status: 200, body: image))
        await http.waitForRequests(2)
        var disk = CoverDiskCache(folder: folder)
        XCTAssertEqual(disk.read(url)?.data, image)
        let canceled = await http.canceled
        XCTAssertTrue(canceled.isEmpty)
        await http.complete(1, .init(status: 200, body: image))
        _ = await next.value
    }

    func testCanceledPlaybackStillReturnsAndStoresImage() async throws {
        let folder = try folder()
        let http = CoverTestHTTP()
        let store = store(folder, http)
        let request = Task { [url] in await store.file(for: url, use: .playback) }
        await http.waitForRequests(1)
        request.cancel()
        await http.complete(0, .init(status: 200, body: image))
        let result = await request.value
        XCTAssertEqual(result?.data, image)
        var disk = CoverDiskCache(folder: folder)
        XCTAssertEqual(disk.read(url)?.data, image)
    }

    func testTenViewsUseSixPlacesAndAllFinish() async throws {
        let http = CoverTestHTTP()
        let store = store(try folder(), http)
        let urls = (0..<10).map { url.appendingPathComponent(String($0)) }
        let tasks = urls.map { url in Task { [url] in await store.file(for: url, use: .view) } }
        await http.waitForRequests(6)
        while await store.waitingLoads < 4 { await Task.yield() }
        let initial = await http.count
        XCTAssertEqual(initial, 6)
        for index in 0..<10 {
            await http.waitForRequests(index + 1)
            await http.complete(index, .init(status: 200, body: image))
        }
        for task in tasks {
            let result = await task.value
            XCTAssertEqual(result?.data, image)
        }
        let maximum = await http.maximumActive
        XCTAssertEqual(maximum, 6)
    }

    func testWaitingViewsStartInOrderAndCanceledViewSendsNothing() async throws {
        let http = CoverTestHTTP()
        let store = store(try folder(), http, maximumLoads: 1)
        let first = Task { [url] in await store.file(for: url, use: .view) }
        await http.waitForRequests(1)
        let canceledURL = url.appendingPathComponent("canceled")
        let canceled = Task { await store.file(for: canceledURL, use: .view) }
        while await store.waitingLoads < 1 { await Task.yield() }
        let nextURL = url.appendingPathComponent("next")
        let next = Task { await store.file(for: nextURL, use: .view) }
        while await store.waitingLoads < 2 { await Task.yield() }
        let lastURL = url.appendingPathComponent("last")
        let last = Task { await store.file(for: lastURL, use: .view) }
        while await store.waitingLoads < 3 { await Task.yield() }
        canceled.cancel()
        let result = await canceled.value
        XCTAssertNil(result)
        while await store.waitingLoads != 2 { await Task.yield() }
        await http.complete(0, .init(status: 200, body: image))
        await http.waitForRequests(2)
        let nextRequest = await http.requests[1]
        XCTAssertEqual(nextRequest.url, nextURL)
        await http.complete(1, .init(status: 200, body: image))
        await http.waitForRequests(3)
        let lastRequest = await http.requests[2]
        XCTAssertEqual(lastRequest.url, lastURL)
        await http.complete(2, .init(status: 200, body: image))
        _ = await [first.value, next.value, last.value]
        let count = await http.count
        XCTAssertEqual(count, 3)
    }

    func testCanceledWaitingViewSendsNoRequestAtDefaultLimit() async throws {
        let http = CoverTestHTTP()
        let store = store(try folder(), http)
        let views = (0..<6).map { index in
            Task { [url] in await store.file(for: url.appendingPathComponent(String(index)), use: .view) }
        }
        await http.waitForRequests(6)

        let canceledURL = url.appendingPathComponent("canceled")
        let canceled = Task { await store.file(for: canceledURL, use: .view) }
        while await store.waitingLoads != 1 { await Task.yield() }
        canceled.cancel()
        let canceledResult = await canceled.value
        XCTAssertNil(canceledResult)
        while await store.waitingLoads != 0 { await Task.yield() }

        let nextURL = url.appendingPathComponent("next")
        let next = Task { await store.file(for: nextURL, use: .view) }
        while await store.waitingLoads != 1 { await Task.yield() }
        let response = CoverHTTPResponse(status: 200, body: image)
        await http.complete(0, response)
        await http.waitForRequests(7)
        let nextRequest = await http.requests[6]
        XCTAssertEqual(nextRequest.url, nextURL)

        for index in 1..<7 { await http.complete(index, response) }
        for view in views { _ = await view.value }
        let nextResult = await next.value
        XCTAssertEqual(nextResult?.data, image)
        let requests = await http.requests
        XCTAssertFalse(requests.contains { $0.url == canceledURL })
        XCTAssertEqual(requests.count, 7)
    }

    func testPlaybackBypassesSixPlacesAndPromotesWaitingView() async throws {
        let http = CoverTestHTTP()
        let store = store(try folder(), http)
        let views = (0..<6).map { index in
            Task { [url] in await store.file(for: url.appendingPathComponent(String(index)), use: .view) }
        }
        await http.waitForRequests(6)
        let waitingURL = url.appendingPathComponent("waiting")
        let waiting = Task { await store.file(for: waitingURL, use: .view) }
        while await store.waitingLoads != 1 { await Task.yield() }
        let joined = Task { await store.file(for: waitingURL, use: .playback) }
        await http.waitForRequests(7)
        while await store.sharedRequests == 0 { await Task.yield() }
        let promoted = await http.requests[6]
        XCTAssertEqual(promoted.url, waitingURL)
        let playback = Task { [url] in await store.file(for: url, use: .playback) }
        await http.waitForRequests(8)
        let maximum = await http.maximumActive
        XCTAssertEqual(maximum, 8)
        for index in 0..<8 { await http.complete(index, .init(status: 200, body: image)) }
        for view in views { _ = await view.value }
        let results = await [waiting.value, joined.value, playback.value]
        XCTAssertTrue(results.allSatisfy { $0?.data == image })
    }

    func testSevenDayBoundaryAnd304KeepBytesAndSetCheckTime() async throws {
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder)
        disk.write(image, for: url, etag: "tag", lastModified: "date", checkedAt: epoch)
        let clock = CoverTestClock(epoch.addingTimeInterval(7 * 86400 - 1))
        let http = CoverTestHTTP()
        let store = store(folder, http, now: { clock.now() })
        let fresh = await store.file(for: url, use: .view)
        XCTAssertEqual(fresh?.data, image)
        let before = await http.count
        XCTAssertEqual(before, 0)
        clock.advance(1)
        let stale = await store.file(for: url, use: .view)
        XCTAssertEqual(stale?.data, image)
        XCTAssertEqual(stale?.cameFromDisk, true)
        await http.waitForRequests(1)
        _ = await store.file(for: url, use: .view)
        let request = await http.requests[0]
        XCTAssertEqual(request.headers, ["If-None-Match": "tag"])
        XCTAssertEqual(request.maximumBytes, ArtworkPolicy.urlMaximumBytes)
        await http.complete(0, .init(status: 304))
        while await store.activeChecks > 0 { await Task.yield() }
        var restarted = CoverDiskCache(folder: folder)
        let hit = try XCTUnwrap(restarted.read(url))
        XCTAssertEqual(hit.entry.checkedAt, clock.now())
        XCTAssertEqual(hit.data, image)
        _ = await store.file(for: url, use: .view)
        let count = await http.count
        XCTAssertEqual(count, 1)
    }

    func testStale200ReplacesBytesAndNoStoreRemovesOldEntry() async throws {
        for noStore in [false, true] {
            let folder = try folder()
            var disk = CoverDiskCache(folder: folder)
            disk.write(image, for: url, etag: nil, lastModified: "date", checkedAt: epoch)
            let http = CoverTestHTTP()
            let time = epoch.addingTimeInterval(7 * 86400)
            let store = store(folder, http, now: { time })
            let stale = await store.file(for: url, use: .view)
            XCTAssertEqual(stale?.data, image)
            await http.waitForRequests(1)
            let request = await http.requests[0]
            XCTAssertEqual(request.headers, ["If-Modified-Since": "date"])
            let replacement = Data([1, 4])
            await http.complete(0, .init(status: 200, etag: "new", cacheControl: noStore ? "No-Store, private" : nil,
                                         body: replacement))
            while await store.activeChecks > 0 { await Task.yield() }
            var restarted = CoverDiskCache(folder: folder)
            let hit = restarted.read(url)
            XCTAssertEqual(hit?.data, noStore ? nil : replacement)
            XCTAssertEqual(hit?.entry.etag, noStore ? nil : "new")
        }
    }

    func testFailedChecksKeepBytesAndWaitOneHour() async throws {
        for failure in 0..<3 {
            let folder = try folder()
            var disk = CoverDiskCache(folder: folder)
            disk.write(image, for: url, etag: "tag", lastModified: nil, checkedAt: epoch)
            let clock = CoverTestClock(epoch.addingTimeInterval(7 * 86400))
            let http = CoverTestHTTP()
            let store = store(folder, http, now: { clock.now() })
            _ = await store.file(for: url, use: .view)
            await http.waitForRequests(1)
            if failure == 0 { await http.fail(0) }
            else { await http.complete(0, .init(status: failure == 1 ? 500 : 200, body: Data([9]))) }
            while await store.activeChecks > 0 { await Task.yield() }
            clock.advance(3599)
            let cached = await store.file(for: url, use: .view)
            XCTAssertEqual(cached?.data, image)
            let count = await http.count
            XCTAssertEqual(count, 1)
            clock.advance(1)
            _ = await store.file(for: url, use: .view)
            await http.waitForRequests(2)
            await http.complete(1, .init(status: 304))
            while await store.activeChecks > 0 { await Task.yield() }
        }
    }

    func testChecksShareTheViewLimit() async throws {
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder)
        disk.write(image, for: url, etag: nil, lastModified: nil, checkedAt: epoch)
        let http = CoverTestHTTP()
        let time = epoch.addingTimeInterval(7 * 86400)
        let store = store(folder, http, maximumLoads: 1, now: { time })
        let view = Task { [url] in await store.file(for: url.appendingPathComponent("other"), use: .view) }
        await http.waitForRequests(1)
        let cached = await store.file(for: url, use: .view)
        XCTAssertEqual(cached?.data, image)
        while await store.waitingLoads != 1 { await Task.yield() }
        let count = await http.count
        XCTAssertEqual(count, 1)
        await http.complete(0, .init(status: 200, body: image))
        await http.waitForRequests(2)
        await http.complete(1, .init(status: 304))
        _ = await view.value
        while await store.activeChecks > 0 { await Task.yield() }
        let maximum = await http.maximumActive
        XCTAssertEqual(maximum, 1)
    }

    func testALateCheckKeepsACoverThatADownloadStored() async throws {
        let late = [CoverHTTPResponse(status: 304), CoverHTTPResponse(status: 304, cacheControl: "no-store"),
                    CoverHTTPResponse(status: 200, body: Data([1, 9]))]
        for response in late {
            let folder = try folder()
            var disk = CoverDiskCache(folder: folder)
            disk.write(image, for: url, etag: "old", lastModified: nil, checkedAt: epoch)
            let http = CoverTestHTTP()
            let time = epoch.addingTimeInterval(7 * 86400)
            let store = store(folder, http, now: { time })
            let first = await store.file(for: url, use: .view)
            let old = try XCTUnwrap(first)
            await http.waitForRequests(1)
            await store.remove(old, for: url)
            let download = Task { [url] in await store.file(for: url, use: .playback) }
            await http.waitForRequests(2)
            let newer = Data([1, 4])
            await http.complete(1, .init(status: 200, etag: "new", body: newer))
            _ = await download.value
            await http.complete(0, response)
            while await store.activeChecks > 0 { await Task.yield() }
            var restarted = CoverDiskCache(folder: folder)
            let hit = try XCTUnwrap(restarted.read(url))
            XCTAssertEqual(hit.data, newer)
            XCTAssertEqual(hit.entry.etag, "new")
        }
    }

    func testARemoveOfAnOldFileKeepsTheReplacement() async throws {
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder)
        disk.write(image, for: url, etag: "old", lastModified: nil, checkedAt: epoch)
        let http = CoverTestHTTP()
        let time = epoch.addingTimeInterval(7 * 86400)
        let store = store(folder, http, now: { time })
        let first = await store.file(for: url, use: .view)
        let old = try XCTUnwrap(first)
        await http.waitForRequests(1)
        let replacement = Data([1, 4])
        await http.complete(0, .init(status: 200, body: replacement))
        while await store.activeChecks > 0 { await Task.yield() }
        await store.remove(old, for: url)
        let second = await store.file(for: url, use: .view)
        let current = try XCTUnwrap(second)
        XCTAssertEqual(current.data, replacement)
        await store.remove(current, for: url)
        var restarted = CoverDiskCache(folder: folder)
        XCTAssertNil(restarted.read(url))
    }

    func testChecksUseTwoPlacesAndViewsGoFirst() async throws {
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder)
        let stale = (0..<4).map { url.appendingPathComponent("stale\($0)") }
        for address in stale { disk.write(image, for: address, etag: nil, lastModified: nil, checkedAt: epoch) }
        let http = CoverTestHTTP()
        let time = epoch.addingTimeInterval(7 * 86400)
        let store = store(folder, http, maximumLoads: 3, now: { time })
        for address in stale { _ = await store.file(for: address, use: .view) }
        await http.waitForRequests(2)
        while await store.waitingLoads != 2 { await Task.yield() }
        let views = (0..<2).map { index in
            Task { [url] in await store.file(for: url.appendingPathComponent("view\(index)"), use: .view) }
        }
        await http.waitForRequests(3)
        while await store.waitingLoads != 3 { await Task.yield() }
        await http.complete(0, .init(status: 304))
        await http.waitForRequests(4)
        let requests = await http.requests.map(\.url.lastPathComponent)
        XCTAssertEqual(requests.filter { $0.hasPrefix("stale") }.count, 2)
        XCTAssertEqual(Set(requests.suffix(2)), ["view0", "view1"])
        for index in 1..<4 { await http.complete(index, .init(status: 200, body: image)) }
        await http.waitForRequests(6)
        for index in 4..<6 { await http.complete(index, .init(status: 304)) }
        for view in views {
            let result = await view.value
            XCTAssertEqual(result?.data, image)
        }
        while await store.activeChecks > 0 { await Task.yield() }
    }

    func testAFailedReplacementKeepsTheOldCover() throws {
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder)
        disk.write(image, for: url, etag: "old", lastModified: nil, checkedAt: epoch)
        let manager = FileManager.default
        try manager.setAttributes([.posixPermissions: 0o500], ofItemAtPath: folder.path)
        defer { try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: folder.path) }
        XCTAssertNil(disk.write(Data([1, 4]), for: url, etag: "new", lastModified: nil, checkedAt: epoch))
        XCTAssertEqual(disk.read(url)?.data, image)
        XCTAssertEqual(disk.read(url)?.entry.etag, "old")
    }

    func testDiskLimitIncludesMetadataAndReadOrderSurvivesRestart() throws {
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder, maximumBytes: 650)
        let urls = (0..<12).map { url.appendingPathComponent(String($0)) }
        let bytes = Data(repeating: 1, count: 200)
        for address in urls.prefix(2) {
            disk.write(bytes, for: address, etag: nil, lastModified: nil, checkedAt: epoch)
        }
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        for file in files where file.pathExtension == "data" {
            let date = file.lastPathComponent == CoverDiskCache.key(urls[0]) + ".data" ? epoch : epoch.addingTimeInterval(1)
            try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path)
        }
        var restarted = CoverDiskCache(folder: folder, maximumBytes: 650)
        XCTAssertNotNil(restarted.read(urls[0]))
        var again = CoverDiskCache(folder: folder, maximumBytes: 650)
        again.write(bytes, for: urls[2], etag: nil, lastModified: nil, checkedAt: epoch)
        XCTAssertNil(again.read(urls[1]))
        XCTAssertNotNil(again.read(urls[0]))
        for address in urls.dropFirst(3) {
            again.write(bytes, for: address, etag: nil, lastModified: nil, checkedAt: epoch)
            let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.fileSizeKey])
            let total = try files.reduce(0) { try $0 + ($1.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) }
            XCTAssertLessThanOrEqual(total, 650)
        }
        again.write(Data(repeating: 1, count: 901), for: urls[11], etag: nil, lastModified: nil, checkedAt: epoch)
        XCTAssertNil(again.read(urls[11]))
    }

    func testDiskHandlesOrphansCollisionsAndSystemRemoval() throws {
        let folder = try folder()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try image.write(to: folder.appendingPathComponent("orphan.data"))
        try Data("{}".utf8).write(to: folder.appendingPathComponent("orphan2.json"))
        var disk = CoverDiskCache(folder: folder)
        XCTAssertNil(disk.read(url))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [])
        disk.write(image, for: url, etag: nil, lastModified: nil, checkedAt: epoch)
        let key = CoverDiskCache.key(url)
        XCTAssertEqual(key.count, 32)
        let metadata = folder.appendingPathComponent(key + ".json")
        let wrong = CoverDiskCache.Entry(address: "https://example.com/wrong", checkedAt: epoch)
        try JSONEncoder().encode(wrong).write(to: metadata)
        var restarted = CoverDiskCache(folder: folder)
        XCTAssertNil(restarted.read(url))
        disk.write(image, for: url, etag: nil, lastModified: nil, checkedAt: epoch)
        try FileManager.default.removeItem(at: folder.appendingPathComponent(key + ".data"))
        XCTAssertNil(disk.read(url))
        disk.write(image, for: url, etag: nil, lastModified: nil, checkedAt: epoch)
        try FileManager.default.removeItem(at: folder)
        XCTAssertNil(disk.read(url))
        disk.write(image, for: url, etag: nil, lastModified: nil, checkedAt: epoch)
        XCTAssertEqual(disk.read(url)?.data, image)
    }
}

private actor CoverTestHTTP: CoverHTTP {
    struct Request: Sendable {
        let url: URL
        let headers: [String: String]
        let maximumBytes: Int
    }
    private(set) var requests: [Request] = []
    private(set) var canceled: Set<Int> = []
    private(set) var maximumActive = 0
    private var pending: [Int: CheckedContinuation<CoverHTTPResponse, any Error>] = [:]
    private var requestWaiters: [(Int, CheckedContinuation<Void, Never>)] = []
    var count: Int { requests.count }

    func get(_ url: URL, headers: [String: String], maximumBytes: Int) async throws -> CoverHTTPResponse {
        let index = requests.count
        requests.append(Request(url: url, headers: headers, maximumBytes: maximumBytes))
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                pending[index] = continuation
                maximumActive = max(maximumActive, pending.count)
                notify()
                if Task.isCancelled { cancel(index) }
            }
        } onCancel: {
            Task { await self.cancel(index) }
        }
    }

    func complete(_ index: Int, _ response: CoverHTTPResponse) {
        pending.removeValue(forKey: index)?.resume(returning: response)
    }
    func fail(_ index: Int) { pending.removeValue(forKey: index)?.resume(throwing: URLError(.cannotConnectToHost)) }
    private func cancel(_ index: Int) {
        guard let continuation = pending.removeValue(forKey: index) else { return }
        canceled.insert(index)
        continuation.resume(throwing: CancellationError())
        notify()
    }
    func waitForRequests(_ count: Int) async {
        if requests.count >= count { return }
        await withCheckedContinuation { requestWaiters.append((count, $0)) }
    }
    private func notify() {
        let ready = requestWaiters.filter { requests.count >= $0.0 }
        requestWaiters.removeAll { requests.count >= $0.0 }
        for (_, continuation) in ready { continuation.resume() }
    }
}

private final class CoverTestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var date: Date
    init(_ date: Date) { self.date = date }
    func now() -> Date { lock.withLock { date } }
    func advance(_ seconds: TimeInterval) { lock.withLock { date = date.addingTimeInterval(seconds) } }
}
