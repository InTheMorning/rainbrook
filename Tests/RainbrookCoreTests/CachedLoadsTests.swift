import Foundation
import XCTest
@testable import RainbrookCore

final class CachedLoadsTests: XCTestCase {
    // ADR 0033 §The early download: a value that loaded early comes from the cache, with no second load.
    func testValueThatLoadedEarlyComesFromTheCache() async {
        let loads = CachedLoads<String, Int>(capacity: 8)
        let counter = LoadCounter()
        let early = await loads.value(for: "a") { await counter.load(1) }
        let later = await loads.value(for: "a") { await counter.load(2) }
        XCTAssertEqual(early, 1)
        XCTAssertEqual(later, 1)
        let count = await counter.count
        XCTAssertEqual(count, 1)
    }

    // ADR 0033 §The shared load: a request while the load of the same key runs gets that result, with no second load.
    func testRequestWhileLoadRunsSharesTheLoad() async {
        let loads = CachedLoads<String, Int>(capacity: 8)
        let gate = LoadGate()
        let counter = LoadCounter()
        async let first = loads.value(for: "a") { await gate.wait(); return await counter.load(1) }
        await gate.waitForWaiter()
        async let second = loads.value(for: "a") { await counter.load(2) }
        // Open the gate only after the second request joined the running load.
        while await loads.sharedRequests == 0 { await Task.yield() }
        await gate.open()
        let results = await [first, second]
        XCTAssertEqual(results, [1, 1])
        let count = await counter.count
        XCTAssertEqual(count, 1)
    }

    // A failed load keeps nothing, so the next request loads again (ADR 0022 §The artwork retry).
    func testNilResultIsNotKept() async {
        let loads = CachedLoads<String, Int>(capacity: 8)
        let failed = await loads.value(for: "a") { nil }
        let loaded = await loads.value(for: "a") { 3 }
        XCTAssertNil(failed)
        XCTAssertEqual(loaded, 3)
    }

    // ADR 0033 §The shared load: a canceled caller does not stop the load. The result goes into the cache.
    func testCanceledCallerDoesNotStopTheLoad() async {
        let loads = CachedLoads<String, Int>(capacity: 8)
        let gate = LoadGate()
        let caller = Task { await loads.value(for: "a") { await gate.wait(); return Task.isCancelled ? nil : 4 } }
        await gate.waitForWaiter()
        caller.cancel()
        await gate.open()
        _ = await caller.value
        let later = await loads.value(for: "a") { 5 }
        XCTAssertEqual(later, 4)
    }

    func testCanceledCallerReturnsBeforeTheOtherCallerAndLoadContinues() async {
        let loads = stoppingLoads()
        let gate = LoadGate()
        let first = Task { await loads.value(for: "a") { await gate.wait(); return 1 } }
        await gate.waitForWaiter()
        let second = Task { await loads.value(for: "a") { 2 } }
        while await loads.sharedRequests == 0 { await Task.yield() }
        first.cancel()
        let canceled = await first.value
        XCTAssertNil(canceled)
        await gate.open()
        let result = await second.value
        XCTAssertEqual(result, 1)
    }

    func testLastCancellationFreesKeyAndOldCompletionCannotReplaceNewLoad() async {
        let loads = stoppingLoads()
        let oldGate = LoadGate()
        let newGate = LoadGate()
        let first = Task { await loads.value(for: "a") { await oldGate.wait(); return 1 } }
        await oldGate.waitForWaiter()
        first.cancel()
        let canceled = await first.value
        XCTAssertNil(canceled)
        let next = Task { await loads.value(for: "a") { await newGate.wait(); return 2 } }
        await newGate.waitForWaiter()
        await oldGate.open()
        let joined = Task { await loads.value(for: "a") { 3 } }
        while await loads.sharedRequests == 0 { await Task.yield() }
        await newGate.open()
        let values = await [next.value, joined.value]
        XCTAssertEqual(values, [2, 2])
        let cached = await loads.value(for: "a") { 4 }
        XCTAssertEqual(cached, 2)
    }

    func testPlaybackCancellationKeepsItsCallerAndResult() async {
        let loads = stoppingLoads()
        let gate = LoadGate()
        let caller = Task { await loads.value(for: "a", keepsRunning: true) { await gate.wait(); return 7 } }
        await gate.waitForWaiter()
        caller.cancel()
        await gate.open()
        let result = await caller.value
        XCTAssertEqual(result, 7)
    }

    func testAlreadyCanceledCallerDoesNotLoadExceptInPersistentModes() async {
        for mode in 0..<3 {
            let loads = mode == 0 ? CachedLoads<String, Int>(capacity: 8) : stoppingLoads()
            let gate = LoadGate()
            let counter = LoadCounter()
            let caller = Task {
                await gate.wait()
                return await loads.value(for: "a", keepsRunning: mode == 2) { await counter.load(1) }
            }
            await gate.waitForWaiter()
            caller.cancel()
            await gate.open()
            let result = await caller.value
            let count = await counter.count
            XCTAssertEqual(count, mode == 1 ? 0 : 1)
            XCTAssertEqual(result, mode == 1 ? nil : 1)
        }
    }

    func testRemoveAllKeepsRunningLoadsAndCostEvictsOldValues() async {
        let loads = CachedLoads<String, Int>(capacity: 8, costLimit: 5, stopsWithLastCaller: true, cost: { $0 })
        _ = await loads.value(for: "a") { 3 }
        _ = await loads.value(for: "b") { 3 }
        let evicted = await loads.value(for: "a") { 2 }
        XCTAssertEqual(evicted, 2)
        let gate = LoadGate()
        let caller = Task { await loads.value(for: "c") { await gate.wait(); return 5 } }
        await gate.waitForWaiter()
        await loads.removeAll()
        await gate.open()
        let result = await caller.value
        let cached = await loads.value(for: "c") { 1 }
        XCTAssertEqual(result, 5)
        XCTAssertEqual(cached, 5)
        await loads.removeAll()
        let cleared = await loads.value(for: "c") { 1 }
        XCTAssertEqual(cleared, 1)
    }

    func testSynchronousReadBeforeAndAfterLoadAndEviction() async {
        let loads = CachedLoads<String, Int>(capacity: 8, costLimit: 5, stopsWithLastCaller: true, cost: { $0 })
        let gate = LoadGate()
        let caller = Task { await loads.value(for: "a") { await gate.wait(); return 3 } }
        await gate.waitForWaiter()
        XCTAssertNil(loads.cachedValue(for: "a"))
        await gate.open()
        _ = await caller.value
        XCTAssertEqual(loads.cachedValue(for: "a"), 3)
        _ = await loads.value(for: "b") { 4 }
        XCTAssertNil(loads.cachedValue(for: "a"))
        XCTAssertEqual(loads.cachedValue(for: "b"), 4)
        await loads.removeAll()
        XCTAssertNil(loads.cachedValue(for: "b"))
    }

    func testGroupUsesTheLastDecodedKeyUntilEviction() async {
        let loads = CachedLoads<String, Int>(capacity: 8, costLimit: 5, stopsWithLastCaller: true,
                                            groupForKey: { String($0.prefix(1)) }, cost: { $0 })
        _ = await loads.value(for: "a-small") { 2 }
        _ = await loads.value(for: "a-large") { 3 }
        XCTAssertEqual(loads.cachedValue(for: "a-small"), 2)
        XCTAssertEqual(loads.latestCachedValue(in: "a"), 3)
        XCTAssertEqual(loads.cachedValue(for: "a-small"), 2)
        _ = await loads.value(for: "b-small") { 3 }
        XCTAssertNil(loads.latestCachedValue(in: "a"))
        XCTAssertEqual(loads.latestCachedValue(in: "b"), 3)
        await loads.removeAll()
        XCTAssertNil(loads.latestCachedValue(in: "b"))
    }

    private func stoppingLoads() -> CachedLoads<String, Int> {
        CachedLoads(capacity: 8, costLimit: 100, stopsWithLastCaller: true, cost: { $0 })
    }

}

private actor LoadCounter {
    private(set) var count = 0
    func load(_ value: Int) -> Int { count += 1; return value }
}

/// Holds a load until `open()`.
private actor LoadGate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var waiterArrived: [CheckedContinuation<Void, Never>] = []
    private var hasWaiter = false

    func wait() async {
        hasWaiter = true
        waiterArrived.forEach { $0.resume() }
        waiterArrived.removeAll()
        guard !isOpen else { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func waitForWaiter() async {
        guard !hasWaiter else { return }
        await withCheckedContinuation { waiterArrived.append($0) }
    }

    func open() {
        isOpen = true
        waiters.forEach { $0.resume() }
        waiters.removeAll()
    }
}
