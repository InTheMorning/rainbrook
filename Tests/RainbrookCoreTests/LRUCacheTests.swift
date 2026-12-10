import Foundation
import XCTest
@testable import RainbrookCore

final class LRUCacheTests: XCTestCase {
    func testDropsTheLeastRecentEntryAfterAReadKeepsItRecent() {
        var cache = LRUCache<String, Int>(capacity: 2)
        cache.insert(1, for: "A")
        cache.insert(2, for: "B")
        XCTAssertEqual(cache.value(for: "A"), 1)
        cache.insert(3, for: "C")

        XCTAssertEqual(cache.count, 2)
        XCTAssertEqual(cache.value(for: "A"), 1)
        XCTAssertEqual(cache.value(for: "C"), 3)
        XCTAssertNil(cache.value(for: "B"))
    }

    func testCapacityZeroStoresNothing() {
        var cache = LRUCache<String, Int>(capacity: 0)
        cache.insert(1, for: "A")

        XCTAssertEqual(cache.count, 0)
        XCTAssertNil(cache.value(for: "A"))
    }

    func testNegativeCapacityStoresNothing() {
        var cache = LRUCache<String, Int>(capacity: -1)
        cache.insert(1, for: "A")

        XCTAssertEqual(cache.count, 0)
        XCTAssertNil(cache.value(for: "A"))
    }

    func testCostAndCapacityLimitsAfterReplacementAndRead() {
        var cache = LRUCache<String, Int>(capacity: 3, costLimit: 6)
        cache.insert(1, for: "a", cost: 2)
        cache.insert(2, for: "b", cost: 2)
        cache.insert(3, for: "c", cost: 2)
        _ = cache.value(for: "a")
        cache.insert(4, for: "d", cost: 3)
        XCTAssertNil(cache.value(for: "b"))
        XCTAssertNil(cache.value(for: "c"))
        XCTAssertEqual(cache.value(for: "a"), 1)
        cache.insert(5, for: "a", cost: 7)
        XCTAssertNil(cache.value(for: "a"))
        XCTAssertEqual(cache.value(for: "d"), 4)
        cache.insert(6, for: "d", cost: 1)
        cache.insert(7, for: "e", cost: 5)
        XCTAssertEqual(cache.count, 2)
        cache.removeAll()
        XCTAssertEqual(cache.count, 0)
        cache.insert(8, for: "f", cost: 6)
        XCTAssertEqual(cache.value(for: "f"), 8)
    }

    func testCostArithmeticDoesNotOverflow() {
        var cache = LRUCache<String, Int>(capacity: 3, costLimit: .max)
        cache.insert(1, for: "a", cost: .max)
        cache.insert(2, for: "b", cost: 1)
        XCTAssertNil(cache.value(for: "a"))
        XCTAssertEqual(cache.value(for: "b"), 2)
    }
}
