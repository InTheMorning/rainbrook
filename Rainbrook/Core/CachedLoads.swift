import Foundation

/// Gives each value from an `LRUCache`, or from one load for each key.
/// ADR 0033 §The shared load: two requests for the same key while a load runs get the result of that one load.
public actor CachedLoads<Key: Hashable & Sendable, Value: Sendable> {
    private var cache: LRUCache<Key, Value>
    /// The load that runs now for each key.
    private var running: [Key: Task<Value?, Never>] = [:]
    /// The number of requests that got the result of a load that ran. The tests read it.
    private(set) var sharedRequests = 0

    public init(capacity: Int) {
        cache = LRUCache(capacity: capacity)
    }

    /// Gives the value from the cache, or the result of the load that runs for the key.
    /// When no load runs for the key, starts `load`. The cache keeps a non-nil result. A nil result is not kept.
    /// A canceled caller does not stop the load, so a later request can use its result (ADR 0033 §The shared load).
    public func value(for key: Key, load: @escaping @Sendable () async -> Value?) async -> Value? {
        if let cached = cache.value(for: key) {
            return cached
        }
        if let task = running[key] {
            sharedRequests += 1
            return await task.value
        }
        let task = Task { await load() }
        running[key] = task
        let result = await task.value
        running[key] = nil
        if let result {
            cache.insert(result, for: key)
        }
        return result
    }
}
