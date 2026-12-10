import Foundation

/// A cache with a fixed capacity. The cache removes its oldest entry first.
/// ADR 0008 §Artwork names this rule for the artwork cache.
public struct LRUCache<Key: Hashable & Sendable, Value: Sendable>: Sendable {
    private let capacity: Int
    private let costLimit: Int
    private var costs: [Key: Int] = [:]
    private var totalCost = 0
    private var storage: [Key: Value] = [:]
    /// The keys from oldest to most recent.
    private var order: [Key] = []

    public init(capacity: Int) {
        self.init(capacity: capacity, costLimit: .max)
    }

    public init(capacity: Int, costLimit: Int) {
        self.capacity = max(0, capacity)
        self.costLimit = max(0, costLimit)
    }

    /// The number of entries in the cache.
    public var count: Int {
        storage.count
    }

    /// Gives the value for the key, and marks the key as the most recent.
    /// Gives nil when the key is not in the cache.
    public mutating func value(for key: Key) -> Value? {
        guard let value = storage[key] else {
            return nil
        }
        markMostRecent(key)
        return value
    }

    /// Stores the value for the key as the most recent entry.
    /// Removes the oldest entry when the cache is full.
    /// Stores nothing when the capacity is 0 or less.
    public mutating func insert(_ value: Value, for key: Key) {
        insert(value, for: key, cost: 0)
    }

    public mutating func insert(_ value: Value, for key: Key, cost: Int) {
        remove(key)
        let cost = max(0, cost)
        guard capacity > 0, cost <= costLimit else { return }
        while !order.isEmpty && (order.count >= capacity || totalCost > costLimit - cost) {
            remove(order[0])
        }
        storage[key] = value
        costs[key] = cost
        totalCost += cost
        order.append(key)
    }

    public mutating func removeAll() {
        storage.removeAll()
        costs.removeAll()
        order.removeAll()
        totalCost = 0
    }

    private mutating func remove(_ key: Key) {
        storage.removeValue(forKey: key)
        totalCost -= costs.removeValue(forKey: key) ?? 0
        order.removeAll { $0 == key }
    }

    private mutating func markMostRecent(_ key: Key) {
        if let index = order.firstIndex(of: key) {
            order.remove(at: index)
        }
        order.append(key)
    }
}
