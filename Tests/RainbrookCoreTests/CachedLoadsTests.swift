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
