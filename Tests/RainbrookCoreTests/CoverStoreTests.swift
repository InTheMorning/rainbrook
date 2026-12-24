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

    private let imageCache = "https://images.example/art"

    private var request: CoverRequest {
        CoverRequest(cover: Cover(url.absoluteString, source: .index)!, side: 192)
    }

    private func copyStore(_ folder: URL, _ http: CoverTestHTTP, now: @escaping @Sendable () -> Date = { Date() },
                           wait: @escaping @Sendable (ContinuousClock.Instant) async throws -> Void = { try await Task.sleep(until: $0) })
        -> CoverStore {
        CoverStore(disk: CoverDiskCache(folder: folder), http: http, maximumLoads: 1,
                   isImage: { $0 == UITestLaunchData.animatedWebP || $0.first == 1 }, now: now, wait: wait)
    }

    func testCopiesUseTheCurrentImageCacheOnlyForIndexCovers() async throws {
        let http = CoverTestHTTP()
        let store = copyStore(try folder(), http)
        let request = self.request
        let withoutBase = await store.copy(for: request, use: .view)
        XCTAssertNil(withoutBase)
        store.setImageCache(imageCache)
        for source in [CoverSource.privateFeed, .relay] {
            let cover = try XCTUnwrap(Cover(url.absoluteString, source: source))
            let result = await store.copy(for: CoverRequest(cover: cover, side: 192), use: .view)
            XCTAssertNil(result)
        }
        let count = await http.count
        XCTAssertEqual(count, 0)
        let copy = CoverRequest(cover: request.cover, side: 512)
        for (index, base) in [imageCache, "https://other-images.example/art"].enumerated() {
            store.setImageCache(base)
            let load = Task { await store.copy(for: copy, use: .view) }
            await http.waitForRequests(index + 1)
            let network = await http.requests[index]
            XCTAssertEqual(network.url.absoluteString,
                           try coverAddress(base: base, coverUrl: request.cover.address, side: .px512))
            await http.complete(index, .init(status: 200, body: UITestLaunchData.animatedWebP))
            let result = await load.value
            XCTAssertEqual(result?.data, UITestLaunchData.animatedWebP)
        }
    }

    func testEarlyFailuresRequestOnlyTheCopyAndDoNotPauseCopies() async throws {
        let http = CoverTestHTTP()
        let store = copyStore(try folder(), http)
        store.setImageCache(imageCache)
        let request = self.request
        let original = await store.file(for: url, use: .early)
        XCTAssertNil(original)

        for index in 0..<5 {
            let target = index == 4 ? self.earlyRequest("missing") : request
            let load = Task { await store.copy(for: target, use: .early) }
            await http.waitForRequests(index + 1)
            let address = await http.requests[index].url
            XCTAssertEqual(address, target.copy?.downloadURL(imageCache: imageCache))
            switch index {
            case 0..<3: await http.fail(index)
            case 3: await http.complete(index, .init(status: 200, body: image))
            default: await http.complete(index, .init(status: 404))
            }
            let result = await load.value
            XCTAssertNil(result)
        }

        let missing = earlyRequest("missing")
        let suppressed = await store.copy(for: missing, use: .view)
        XCTAssertNil(suppressed)
        let fallback = Task { await store.file(for: missing.cover.url, use: .view) }
        await http.waitForRequests(6)
        let address = await http.requests[5].url
        XCTAssertEqual(address, missing.cover.url)
        await http.complete(5, .init(status: 200, body: image))
        let result = await fallback.value
        XCTAssertEqual(result?.data, image)
    }

    func testWaitingViewThenEarlyThenCheckWithOnePlace() async throws {
        let directory = try folder()
        var disk = CoverDiskCache(folder: directory)
        disk.write(image, for: url, etag: nil, lastModified: nil, checkedAt: epoch)
        let time = epoch.addingTimeInterval(7 * 86400)
        let http = CoverTestHTTP()
        let store = copyStore(directory, http, now: { time })
        store.setImageCache(imageCache)
        let busyURL = url.appendingPathComponent("busy")
        let busy = Task { await store.file(for: busyURL, use: .view) }
        await http.waitForRequests(1)
        _ = await store.file(for: url, use: .view)
        while await store.waitingLoads != 1 { await Task.yield() }

        let early = earlyRequest("early")
        let promoted = earlyRequest("promoted")
        let first = Task { await store.copy(for: early, use: .early) }
        while await store.waitingLoads != 2 { await Task.yield() }
        let second = Task { await store.copy(for: promoted, use: .early) }
        while await store.waitingLoads != 3 { await Task.yield() }
        let viewURL = url.appendingPathComponent("view")
        let view = Task { await store.file(for: viewURL, use: .view) }
        while await store.waitingLoads != 4 { await Task.yield() }
        let joined = Task { await store.copy(for: promoted, use: .view) }
        while await store.sharedRequests == 0 { await Task.yield() }

        await http.complete(0, .init(status: 200, body: image))
        for (offset, address) in [viewURL, promoted.copy?.downloadURL(imageCache: imageCache),
                                  early.copy?.downloadURL(imageCache: imageCache), url].enumerated() {
            let index = offset + 1
            await http.waitForRequests(index + 1)
            let actual = await http.requests[index].url
            XCTAssertEqual(actual, address)
            await http.complete(index, .init(status: index == 4 ? 304 : 200, body: UITestLaunchData.animatedWebP))
        }
        let secondResult = await second.value
        let shared = await joined.value
        XCTAssertEqual(secondResult?.data, UITestLaunchData.animatedWebP)
        XCTAssertEqual(shared?.data, secondResult?.data)
        _ = await busy.value
        _ = await view.value
        _ = await first.value
    }

    func testCanceledWaitingEarlySendsNoRequest() async throws {
        let http = CoverTestHTTP()
        let store = copyStore(try folder(), http)
        store.setImageCache(imageCache)
        let request = self.request
        let busyURL = url.appendingPathComponent("busy")
        let busy = Task { await store.file(for: busyURL, use: .view) }
        await http.waitForRequests(1)
        let early = Task { await store.copy(for: request, use: .early) }
        while await store.waitingLoads != 1 { await Task.yield() }
        early.cancel()
        let canceled = await early.value
        XCTAssertNil(canceled)
        while await store.waitingLoads != 0 { await Task.yield() }
        await http.complete(0, .init(status: 200, body: image))
        _ = await busy.value
        let count = await http.count
        XCTAssertEqual(count, 1)
    }

    /// ADR 0049 item 30: a place becomes free after the cancel and before the shared load stops.
    func testEarlyCanceledAsAPlaceBecomesFreeSendsNoRequest() async throws {
        for _ in 0..<100 {
            let http = CoverTestHTTP()
            let toCancel = CanceledTask()
            // The store calls isImage and gives the place free with no other work between them.
            let store = CoverStore(disk: CoverDiskCache(folder: try folder()), http: http, maximumLoads: 1,
                                   isImage: { _ in toCancel.cancel(); return true })
            store.setImageCache(imageCache)
            let request = self.request
            let busyURL = url.appendingPathComponent("busy")
            let busy = Task { await store.file(for: busyURL, use: .view) }
            await http.waitForRequests(1)
            let early = Task { await store.copy(for: request, use: .early) }
            toCancel.set(early)
            while await store.waitingLoads != 1 { await Task.yield() }
            await http.complete(0, .init(status: 200, body: image))
            _ = await busy.value
            _ = await early.value
            while await store.waitingLoads != 0 { await Task.yield() }
            let count = await http.count
            XCTAssertEqual(count, 1)
        }
    }

    /// ADR 0049 item 30: the place of a stopped early load becomes free at once, and a later view starts a new request.
    func testCanceledStartedEarlyStopsItsRequestAndFreesThePlace() async throws {
        let http = CoverTestHTTP()
        let store = copyStore(try folder(), http)
        store.setImageCache(imageCache)
        let request = self.request
        let otherURL = url.appendingPathComponent("other")
        let early = Task { await store.copy(for: request, use: .early) }
        let second = Task { await store.copy(for: request, use: .early) }
        await http.waitForRequests(1)
        while await store.sharedRequests == 0 { await Task.yield() }
        let other = Task { await store.file(for: otherURL, use: .view) }
        while await store.waitingLoads != 1 { await Task.yield() }
        early.cancel()
        let stopped = await early.value
        XCTAssertNil(stopped)
        let before = await http.count
        XCTAssertEqual(before, 1)
        second.cancel()
        _ = await second.value
        let view = Task { await store.copy(for: request, use: .view) }
        await http.waitForRequests(2)
        let started = await http.requests[1].url
        XCTAssertEqual(started, otherURL)
        await http.complete(1, .init(status: 200, body: image))
        await http.waitForRequests(3)
        await http.complete(2, .init(status: 200, body: UITestLaunchData.animatedWebP))
        let shown = await view.value
        XCTAssertEqual(shown?.data, UITestLaunchData.animatedWebP)
        _ = await other.value
        let canceled = await http.canceled
        XCTAssertEqual(canceled, [0])
    }

    /// ADR 0049 item 30: a view that comes at the time of the stop gets the copy, from the old or from a new request.
    func testAViewAtTheTimeOfAnEarlyStopGetsTheCopy() async throws {
        for _ in 0..<100 {
            let http = CoverTestHTTP()
            let store = copyStore(try folder(), http)
            store.setImageCache(imageCache)
            let request = self.request
            let early = Task { await store.copy(for: request, use: .early) }
            let second = Task { await store.copy(for: request, use: .early) }
            await http.waitForRequests(1)
            while await store.sharedRequests == 0 { await Task.yield() }
            early.cancel()
            second.cancel()
            let view = Task { await store.copy(for: request, use: .view) }
            _ = await early.value
            _ = await second.value
            // The view joined request 0, or it starts request 1.
            let answers = Task {
                while !Task.isCancelled {
                    for index in 0..<(await http.count) {
                        await http.complete(index, .init(status: 200, body: UITestLaunchData.animatedWebP))
                    }
                    await Task.yield()
                }
            }
            let shown = await view.value
            answers.cancel()
            XCTAssertEqual(shown?.data, UITestLaunchData.animatedWebP)
        }
    }

    /// ADR 0049 items 16 and 30: a view that asked for the cover keeps the request, also when the view goes away.
    func testAViewKeepsTheRequestOfACanceledEarlyLoad() async throws {
        let http = CoverTestHTTP()
        let store = copyStore(try folder(), http)
        store.setImageCache(imageCache)
        let request = self.request
        let early = Task { await store.copy(for: request, use: .early) }
        await http.waitForRequests(1)
        let view = Task { await store.copy(for: request, use: .view) }
        while await store.sharedRequests == 0 { await Task.yield() }
        view.cancel()
        _ = await view.value
        early.cancel()
        _ = await early.value
        await http.complete(0, .init(status: 200, body: UITestLaunchData.animatedWebP))
        let next = await store.copy(for: request, use: .view)
        XCTAssertEqual(next?.data, UITestLaunchData.animatedWebP)
        let count = await http.count
        XCTAssertEqual(count, 1)
        let canceled = await http.canceled
        XCTAssertTrue(canceled.isEmpty)
    }

    /// ADR 0049 item 30 also applies after the timeout of item 22.
    func testCanceledEarlyLoadStopsItsRequestAfterTheTimeout() async throws {
        let http = CoverTestHTTP()
        let timer = CopyTestTimer()
        let store = copyStore(try folder(), http, wait: timer.wait)
        store.setImageCache(imageCache)
        let request = self.request
        let otherURL = url.appendingPathComponent("other")
        let early = Task { await store.copy(for: request, use: .early) }
        await http.waitForRequests(1)
        let other = Task { await store.file(for: otherURL, use: .view) }
        while await store.waitingLoads != 1 { await Task.yield() }
        _ = await timer.expire()
        // The timeout gives the place to the other cover.
        await http.waitForRequests(2)
        early.cancel()
        let stopped = await early.value
        XCTAssertNil(stopped)
        // The store stops the request in a separate task.
        while await http.canceled.isEmpty { await Task.yield() }
        let canceled = await http.canceled
        XCTAssertEqual(canceled, [0])
        await http.complete(1, .init(status: 200, body: image))
        _ = await other.value
    }

    /// ADR 0049 item 31 also applies to the check of an old copy that only an early load found.
    func testEarlyChecksCountNoConnectionErrorsButAVisibleRowDoes() async throws {
        let http = CoverTestHTTP()
        let folder = try folder()
        let request = self.request
        let address = try XCTUnwrap(request.copy?.downloadURL(imageCache: imageCache))
        var disk = CoverDiskCache(folder: folder)
        disk.write(UITestLaunchData.animatedWebP, for: address, etag: nil, lastModified: nil,
                   checkedAt: epoch.addingTimeInterval(-8 * 24 * 3600), kind: .copy)
        let store = copyStore(folder, http, now: { [epoch] in epoch })
        store.setImageCache(imageCache)
        // The visible row comes during the checks 4 to 6. The three errors then start the pause.
        for index in 0..<6 {
            _ = await store.copy(for: request, use: .early)
            await http.waitForRequests(index + 1)
            let allowed = await http.requests[index].allowsConstrained
            XCTAssertFalse(allowed)
            if index >= 3 { _ = await store.copy(for: request, use: .view) }
            await http.fail(index)
            while await store.activeChecks > 0 { await Task.yield() }
        }
        _ = await store.copy(for: request, use: .view)
        let checks = await store.activeChecks
        XCTAssertEqual(checks, 0)
        let count = await http.count
        XCTAssertEqual(count, 6)
    }

    /// ADR 0049 item 32: the network refuses an early request in Low Data Mode, but not the request of a visible row.
    func testLowDataModeRefusesOnlyRequestsOfEarlyLoads() async throws {
        let http = CoverTestHTTP()
        let store = copyStore(try folder(), http)
        store.setImageCache(imageCache)
        let request = self.request
        for index in 0..<4 {
            let early = Task { await store.copy(for: request, use: .early) }
            await http.waitForRequests(index + 1)
            let allowed = await http.requests[index].allowsConstrained
            XCTAssertFalse(allowed)
            if index < 3 {
                await http.fail(index, CoverHTTPConstrainedError())
                let refused = await early.value
                XCTAssertNil(refused)
            } else {
                let view = Task { await store.copy(for: request, use: .view) }
                while await store.sharedRequests == 0 { await Task.yield() }
                await http.fail(index, CoverHTTPConstrainedError())
                await http.waitForRequests(5)
                let second = await http.requests[4]
                XCTAssertTrue(second.allowsConstrained)
                await http.complete(4, .init(status: 200, body: UITestLaunchData.animatedWebP))
                let shown = await view.value
                XCTAssertEqual(shown?.data, UITestLaunchData.animatedWebP)
                _ = await early.value
            }
        }
    }

    /// ADR 0049 item 28: the early load gives a late copy to the memory cache.
    func testEarlyLoadWaitsForACopyAfterTheTimeout() async throws {
        let http = CoverTestHTTP()
        let timer = CopyTestTimer()
        let store = copyStore(try folder(), http, wait: timer.wait)
        store.setImageCache(imageCache)
        let request = self.request
        let early = Task { await store.copy(for: request, use: .early) }
        await http.waitForRequests(1)
        let view = Task { await store.copy(for: request, use: .view) }
        while await store.sharedRequests == 0 { await Task.yield() }
        _ = await timer.expire()
        let shown = await view.value
        XCTAssertNil(shown)
        let joined = Task { await store.copy(for: request, use: .early) }
        await http.complete(0, .init(status: 200, body: UITestLaunchData.animatedWebP))
        for load in [early, joined] {
            let result = await load.value
            XCTAssertEqual(result?.data, UITestLaunchData.animatedWebP)
        }
        let count = await http.count
        XCTAssertEqual(count, 1)
    }

    private func earlyRequest(_ name: String) -> CoverRequest {
        CoverRequest(cover: Cover(url.appendingPathComponent(name).absoluteString, source: .index)!, side: 192)
    }

    func testMissingCopyWaitsOneHourBeforeRetry() async throws {
        let http = CoverTestHTTP()
        let clock = CoverTestClock(epoch)
        let store = copyStore(try folder(), http, now: clock.now)
        store.setImageCache(imageCache)
        let request = self.request
        let first = Task { await store.copy(for: request, use: .view) }
        await http.waitForRequests(1)
        await http.complete(0, .init(status: 404))
        let missing = await first.value
        XCTAssertNil(missing)

        clock.advance(3599)
        let suppressed = await store.copy(for: request, use: .view)
        XCTAssertNil(suppressed)
        let count = await http.count
        XCTAssertEqual(count, 1)

        clock.advance(1)
        let retry = Task { await store.copy(for: request, use: .view) }
        await http.waitForRequests(2)
        await http.complete(1, .init(status: 200, body: UITestLaunchData.animatedWebP))
        let result = await retry.value
        XCTAssertEqual(result?.data, UITestLaunchData.animatedWebP)
    }

    func testCopyTimeoutReleasesTheSlotAndKeepsTheLateFile() async throws {
        let http = CoverTestHTTP()
        let timer = CopyTestTimer()
        let folder = try folder()
        let store = copyStore(folder, http, wait: timer.wait)
        store.setImageCache(imageCache)
        let request = self.request
        let copyURL = try XCTUnwrap(request.copy?.downloadURL(imageCache: imageCache))
        let clock = ContinuousClock()
        let earliestStart = clock.now
        let first = Task { await store.copy(for: request, use: .view) }
        await http.waitForRequests(1)
        let latestStart = clock.now
        let playback = Task { await store.copy(for: request, use: .playback) }
        while await store.sharedRequests == 0 { await Task.yield() }
        let original = Task { [url] in await store.file(for: url, use: .view) }
        while await store.waitingLoads == 0 { await Task.yield() }

        let deadline = await timer.expire()
        XCTAssertGreaterThanOrEqual(deadline, earliestStart.advanced(by: .seconds(2)))
        XCTAssertLessThanOrEqual(deadline, latestStart.advanced(by: .seconds(2)))
        await http.waitForRequests(2)
        let firstResult = await first.value
        let playbackResult = await playback.value
        XCTAssertNil(firstResult)
        XCTAssertNil(playbackResult)
        let laterCaller = await store.copy(for: request, use: .view)
        XCTAssertNil(laterCaller)

        await http.complete(1, .init(status: 200, body: image))
        let originalResult = await original.value
        XCTAssertEqual(originalResult?.data, image)
        await http.complete(0, .init(status: 200, body: UITestLaunchData.animatedWebP))
        var late = await store.copy(for: request, use: .view)
        while late == nil { late = await store.copy(for: request, use: .view) }
        XCTAssertEqual(late?.data, UITestLaunchData.animatedWebP)
        XCTAssertEqual(late?.cameFromDisk, true)
        let requests = await http.requests
        XCTAssertEqual(requests.map(\.url), [copyURL, url])
    }

    func testCopyTimeStartsWhenTheCopyLeavesTheQueue() async throws {
        let http = CoverTestHTTP()
        let timer = CopyTestTimer()
        let store = copyStore(try folder(), http, wait: timer.wait)
        store.setImageCache(imageCache)
        let request = self.request
        let original = Task { [url] in await store.file(for: url, use: .view) }
        await http.waitForRequests(1)
        let copy = Task { await store.copy(for: request, use: .view) }
        while await store.waitingLoads == 0 { await Task.yield() }
        let released = ContinuousClock().now
        await http.complete(0, .init(status: 200, body: image))
        _ = await original.value
        await http.waitForRequests(2)
        let deadline = await timer.expire()
        XCTAssertGreaterThanOrEqual(deadline, released.advanced(by: .seconds(2)))
        let result = await copy.value
        XCTAssertNil(result)
        await http.complete(1, .init(status: 404))
    }

    func testSlowChecksOfCopiesStayInTheLimitOfTwo() async throws {
        let http = CoverTestHTTP()
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder)
        let requests = try (0..<3).map {
            CoverRequest(cover: try XCTUnwrap(Cover("https://example.com/\($0).jpg", source: .index)), side: 192)
        }
        for request in requests {
            let address = try XCTUnwrap(request.copy?.downloadURL(imageCache: imageCache))
            disk.write(UITestLaunchData.animatedWebP, for: address, etag: nil, lastModified: nil,
                       checkedAt: epoch.addingTimeInterval(-8 * 24 * 3600), kind: .copy)
        }
        let (expired, expire) = AsyncStream<Void>.makeStream()
        let store = CoverStore(disk: CoverDiskCache(folder: folder), http: http, isImage: { _ in true },
                               now: { [epoch] in epoch }, wait: { _ in expire.yield() })
        store.setImageCache(imageCache)
        for request in requests { _ = await store.copy(for: request, use: .view) }
        await http.waitForRequests(2)
        var expiries = expired.makeAsyncIterator()
        for _ in 0..<2 { await expiries.next() }
        for _ in 0..<200 { await Task.yield() }
        let count = await http.count
        XCTAssertEqual(count, 2, "ADR 0049 item 10: a maximum of 2 checks run at the same time.")
        await http.complete(0, .init(status: 304))
        await http.waitForRequests(3)
        await http.complete(1, .init(status: 304))
        await http.complete(2, .init(status: 304))
        while await store.activeChecks > 0 { await Task.yield() }
    }

    func testCheckOfACopyRejectsOtherFormatsAndInvalidImageBytes() async throws {
        let http = CoverTestHTTP()
        let folder = try folder()
        let request = self.request
        let address = try XCTUnwrap(request.copy?.downloadURL(imageCache: imageCache))
        var disk = CoverDiskCache(folder: folder)
        disk.write(UITestLaunchData.animatedWebP, for: address, etag: nil, lastModified: nil,
                   checkedAt: epoch.addingTimeInterval(-8 * 24 * 3600), kind: .copy)
        let store = copyStore(folder, http, now: { [epoch] in epoch })
        store.setImageCache(imageCache)
        for (index, bytes) in [image, Data("RIFF1234WEBP".utf8)].enumerated() {
            _ = await store.copy(for: request, use: .view)
            await http.waitForRequests(index + 1)
            await http.complete(index, .init(status: 200, body: bytes))
            while await store.activeChecks > 0 { await Task.yield() }
            var reopened = CoverDiskCache(folder: folder)
            XCTAssertEqual(reopened.read(address, kind: .copy)?.data, UITestLaunchData.animatedWebP)
        }
    }

    func testPlayerOriginalNeedsAFormatOfThePlayer() async throws {
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder)
        let gif = URL(string: "https://example.com/player.gif")!
        disk.write(UITestLaunchData.animatedWebP, for: url, etag: nil, lastModified: nil, checkedAt: epoch)
        disk.write(Data("GIF89a".utf8), for: gif, etag: nil, lastModified: nil, checkedAt: epoch)
        let store = copyStore(folder, CoverTestHTTP(), now: { [epoch] in epoch })
        let webp = await store.hasPlayerOriginal(at: url)
        let accepted = await store.hasPlayerOriginal(at: gif)
        let absent = await store.hasPlayerOriginal(at: URL(string: "https://example.com/absent.jpg")!)
        XCTAssertFalse(webp)
        XCTAssertTrue(accepted)
        XCTAssertFalse(absent)
    }

    func testCopyConnectionErrorsPauseChecksAndDownloadsForFiveMinutes() async throws {
        let http = CoverTestHTTP()
        let clock = CoverTestClock(epoch)
        let folder = try folder()
        var disk = CoverDiskCache(folder: folder)
        let request = self.request
        let aged = CoverRequest(cover: request.cover, side: 512)
        let agedURL = try XCTUnwrap(aged.copy?.downloadURL(imageCache: imageCache))
        disk.write(UITestLaunchData.animatedWebP, for: agedURL, etag: "aged", lastModified: nil,
                   checkedAt: epoch.addingTimeInterval(-8 * 24 * 3600), kind: .copy)
        let store = copyStore(folder, http, now: clock.now)
        store.setImageCache(imageCache)
        for index in 0..<6 {
            let load = Task { await store.copy(for: request, use: .view) }
            await http.waitForRequests(index + 1)
            if index == 2 { await http.complete(index, .init(status: 503)) }
            else { await http.fail(index) }
            let result = await load.value
            XCTAssertNil(result)
        }

        clock.advance(299)
        let suppressed = await store.copy(for: request, use: .view)
        let cached = await store.copy(for: aged, use: .view)
        XCTAssertNil(suppressed)
        XCTAssertEqual(cached?.data, UITestLaunchData.animatedWebP)
        let count = await http.count
        XCTAssertEqual(count, 6)

        clock.advance(1)
        for index in 6..<9 {
            let retry = Task { await store.copy(for: request, use: .view) }
            await http.waitForRequests(index + 1)
            if index == 8 { await http.complete(index, .init(status: 200, body: UITestLaunchData.animatedWebP)) }
            else { await http.fail(index) }
            let result = await retry.value
            XCTAssertEqual(result?.data, index == 8 ? UITestLaunchData.animatedWebP : nil)
        }
    }

    func testFailedCopyBodyWithStatusResetsTheConnectionCount() async throws {
        let http = CoverTestHTTP()
        let store = copyStore(try folder(), http)
        store.setImageCache(imageCache)
        let request = self.request
        let failures: [any Error] = [URLError(.cannotConnectToHost), URLError(.cannotConnectToHost),
                                     URLError(.dataLengthExceedsMaximum), CancellationError(), CoverHTTPBodyError(status: 200),
                                     URLError(.cannotConnectToHost)]
        for (index, failure) in failures.enumerated() {
            let load = Task { await store.copy(for: request, use: .view) }
            await http.waitForRequests(index + 1)
            await http.fail(index, failure)
            let result = await load.value
            XCTAssertNil(result)
        }
        let retry = Task { await store.copy(for: request, use: .view) }
        await http.waitForRequests(failures.count + 1)
        await http.complete(failures.count, .init(status: 200, body: UITestLaunchData.animatedWebP))
        let result = await retry.value
        XCTAssertEqual(result?.data, UITestLaunchData.animatedWebP)
    }

    func testCopyChecksRejectOtherFormatsAndInvalidImageBytes() async throws {
        let http = CoverTestHTTP()
        let folder = try folder()
        let request = self.request
        let address = try XCTUnwrap(request.copy?.downloadURL(imageCache: imageCache))
        var disk = CoverDiskCache(folder: folder)
        disk.write(image, for: address, etag: nil, lastModified: nil, checkedAt: epoch, kind: .copy)
        let store = copyStore(folder, http, now: { [epoch] in epoch })
        store.setImageCache(imageCache)
        let invalidWebP = Data("RIFF1234WEBP".utf8)
        for (index, bytes) in [image, invalidWebP, UITestLaunchData.animatedWebP].enumerated() {
            let load = Task { await store.copy(for: request, use: .view) }
            await http.waitForRequests(index + 1)
            await http.complete(index, .init(status: 200, body: bytes))
            let result = await load.value
            XCTAssertEqual(result?.data, index == 2 ? bytes : nil)
        }
    }

    func testOriginalAndCopyCanShareAnAddressOnDisk() async throws {
        let folder = try folder()
        let copy = try XCTUnwrap(request.copy?.downloadURL(imageCache: imageCache))
        var disk = CoverDiskCache(folder: folder)
        disk.write(image, for: copy, etag: nil, lastModified: nil, checkedAt: epoch)
        disk.write(UITestLaunchData.animatedWebP, for: copy, etag: nil, lastModified: nil, checkedAt: epoch, kind: .copy)
        let http = CoverTestHTTP()
        let store = copyStore(folder, http, now: { [epoch] in epoch })
        store.setImageCache(imageCache)

        let original = await store.file(for: copy, use: .playback)
        let storedCopy = await store.copy(for: request, use: .view)
        XCTAssertEqual(original?.data, image)
        XCTAssertEqual(storedCopy?.data, UITestLaunchData.animatedWebP)
        if let storedCopy { await store.remove(storedCopy, for: copy) }
        var reopened = CoverDiskCache(folder: folder)
        XCTAssertNil(reopened.read(copy, kind: .copy))
        XCTAssertEqual(reopened.read(copy)?.data, image)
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

private final class CanceledTask: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<CoverFile?, Never>?

    func set(_ task: Task<CoverFile?, Never>) { lock.withLock { self.task = task } }
    func cancel() { lock.withLock { task }?.cancel() }
}

private actor CoverTestHTTP: CoverHTTP {
    struct Request: Sendable {
        let url: URL
        let headers: [String: String]
        let maximumBytes: Int
        let allowsConstrained: Bool
    }
    private(set) var requests: [Request] = []
    private(set) var canceled: Set<Int> = []
    private(set) var maximumActive = 0
    private var pending: [Int: CheckedContinuation<CoverHTTPResponse, any Error>] = [:]
    private var requestWaiters: [(Int, CheckedContinuation<Void, Never>)] = []
    var count: Int { requests.count }

    func get(_ url: URL, headers: [String: String], maximumBytes: Int, allowsConstrained: Bool) async throws
        -> CoverHTTPResponse {
        let index = requests.count
        requests.append(Request(url: url, headers: headers, maximumBytes: maximumBytes,
                                allowsConstrained: allowsConstrained))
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
    func fail(_ index: Int, _ error: any Error = URLError(.cannotConnectToHost)) {
        pending.removeValue(forKey: index)?.resume(throwing: error)
    }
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

private actor CopyTestTimer {
    private var pending: (ContinuousClock.Instant, CheckedContinuation<Void, Never>)?

    func wait(_ deadline: ContinuousClock.Instant) async throws {
        await withCheckedContinuation { pending = (deadline, $0) }
    }

    func expire() async -> ContinuousClock.Instant {
        while pending == nil { await Task.yield() }
        let (deadline, continuation) = pending!
        pending = nil
        continuation.resume()
        return deadline
    }
}
