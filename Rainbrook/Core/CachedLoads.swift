import Foundation

/// Shares one load for each key. ADR 0033 keeps the initial cancellation behavior.
public actor CachedLoads<Key: Hashable & Sendable, Value: Sendable> {
    private struct Caller {
        let continuation: CheckedContinuation<Value?, Never>
        let keepsRunning: Bool
    }
    private struct Load {
        let number: UInt64
        let task: Task<Void, Never>
        var callers: [UInt64: Caller]
    }
    private var cache: LRUCache<Key, Value>
    private var running: [Key: Load] = [:]
    private let stopsWithLastCaller: Bool
    private let cost: @Sendable (Value) -> Int
    private var serial: UInt64 = 0
    private(set) var sharedRequests = 0

    public init(capacity: Int) {
        cache = LRUCache(capacity: capacity)
        stopsWithLastCaller = false
        cost = { _ in 0 }
    }

    public init(capacity: Int, costLimit: Int, stopsWithLastCaller: Bool,
                cost: @escaping @Sendable (Value) -> Int) {
        cache = LRUCache(capacity: capacity, costLimit: costLimit)
        self.stopsWithLastCaller = stopsWithLastCaller
        self.cost = cost
    }

    /// Empties the cache. Loads that run continue.
    public func removeAll() { cache.removeAll() }

    /// A keepsRunning caller waits for the result, also after cancellation.
    /// In the initial mode, cancellation does not stop a caller or its load.
    public func value(for key: Key, keepsRunning: Bool = false,
                      load: @escaping @Sendable () async -> Value?) async -> Value? {
        if stopsWithLastCaller && !keepsRunning && Task.isCancelled { return nil }
        if let value = cache.value(for: key) { return value }
        serial += 1
        let caller = serial
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if stopsWithLastCaller && !keepsRunning && Task.isCancelled {
                    continuation.resume(returning: nil)
                    return
                }
                if running[key] == nil {
                    serial += 1
                    let number = serial
                    let task = Task {
                        let result = await load()
                        self.finish(key, number: number, result: Task.isCancelled ? nil : result)
                    }
                    running[key] = Load(number: number, task: task, callers: [:])
                } else {
                    sharedRequests += 1
                }
                running[key]?.callers[caller] = Caller(continuation: continuation, keepsRunning: keepsRunning)
            }
        } onCancel: {
            Task { await self.cancel(key, caller: caller) }
        }
    }

    private func cancel(_ key: Key, caller: UInt64) {
        guard stopsWithLastCaller, var load = running[key],
              let waiting = load.callers[caller], !waiting.keepsRunning else { return }
        load.callers[caller] = nil
        waiting.continuation.resume(returning: nil)
        if load.callers.isEmpty {
            running[key] = nil
            load.task.cancel()
        } else {
            running[key] = load
        }
    }

    private func finish(_ key: Key, number: UInt64, result: Value?) {
        guard let load = running[key], load.number == number else { return }
        running[key] = nil
        if let result { cache.insert(result, for: key, cost: cost(result)) }
        for caller in load.callers.values { caller.continuation.resume(returning: result) }
    }
}
