import Foundation

public struct EarlyCoverRows<ID: Hashable> {
    private let limit = 10
    private var rows: [ID] = []
    /// An answer of a server can contain the same ID two times, so an ID can have more than one position.
    private var positions: [ID: [Int]] = [:]
    private var visible: [Int: ID] = [:]
    private var goesDown = true
    private var lastRange: ClosedRange<Int>?

    public init() {}

    public mutating func setRows(_ rows: [ID]) {
        self.rows = rows
        positions = Dictionary(grouping: rows.indices) { rows[$0] }
        let old = visible.sorted { $0.key < $1.key }
        visible = old.filter { rows.indices.contains($0.key) && rows[$0.key] == $0.value }
            .reduce(into: [:]) { $0[$1.key] = $1.value }
        for (position, id) in old where visible[position] != id {
            if let free = positions[id]?.first(where: { visible[$0] == nil }) { visible[free] = id }
        }
        lastRange = nil
    }

    /// The row with a repeated ID does not tell its position. The position nearest to the visible rows is the best
    /// answer, and at an equal distance the position in the scroll direction.
    public mutating func appeared(_ id: ID) {
        guard let all = positions[id] else { return }
        let free = all.filter { visible[$0] == nil }
        guard all.count > 1, let range = visibleRange ?? lastRange else {
            if let first = free.first { visible[first] = id }
            return
        }
        func distance(_ position: Int) -> Int { max(range.lowerBound - position, position - range.upperBound, 0) }
        let ordered = goesDown ? free.reversed() : free
        if let nearest = ordered.min(by: { distance($0) < distance($1) }) { visible[nearest] = id }
    }

    /// The row that the scroll direction leaves behind goes away first.
    public mutating func disappeared(_ id: ID) {
        let shown = (positions[id] ?? []).filter { visible[$0] != nil }
        if let position = goesDown ? shown.first : shown.last { visible[position] = nil }
    }

    private var visibleRange: ClosedRange<Int>? {
        guard let first = visible.keys.min(), let last = visible.keys.max() else { return nil }
        return first...last
    }

    /// Call this after a group of changes. A list can report its first rows from the bottom to the top, so one
    /// appear does not give the direction. A fast scroll can remove all visible rows before the next rows appear, so
    /// the last range stays.
    public mutating func updateDirection() {
        guard let range = visibleRange else { return }
        if let lastRange {
            if range.upperBound > lastRange.upperBound {
                goesDown = true
            } else if range.lowerBound < lastRange.lowerBound {
                goesDown = false
            }
        }
        lastRange = range
    }

    var shown: [ID] { Array(visible.values) }

    public var next: [ID] {
        if goesDown, let last = visible.keys.max() {
            return Array(rows[(last + 1)..<min(last + 1 + limit, rows.count)])
        }
        if !goesDown, let first = visible.keys.min() {
            return Array(rows[max(0, first - limit)..<first].reversed())
        }
        return []
    }
}

@MainActor
public final class EarlyCovers {
    private let load: @MainActor (CoverRequest) async -> Void
    private var requests: [CoverRequest] = []
    private var visible: Set<CoverRequest> = []
    private var tasks: [CoverRequest: Task<Void, Never>] = [:]
    private var isConstrained: Bool?

    public init(load: @escaping @MainActor (CoverRequest) async -> Void) {
        self.load = load
    }

    deinit {
        for task in tasks.values { task.cancel() }
    }

    /// A load of a visible row continues, because its row needs the cover. A visible row starts no early load.
    public func update(_ requests: [CoverRequest], visible: [CoverRequest] = [], isConstrained: Bool?) {
        self.visible = Set(visible.compactMap(\.copy))
        var seen: Set<CoverRequest> = []
        self.requests = requests.compactMap { request in
            guard let copy = request.copy, seen.insert(copy).inserted else { return nil }
            return copy
        }
        self.isConstrained = isConstrained
        reconcile()
    }

    public func setConstrained(_ value: Bool?) {
        isConstrained = value
        reconcile()
    }

    private func reconcile() {
        let wanted = isConstrained == false ? requests : []
        let keep = isConstrained == false ? visible.union(wanted) : []
        for request in tasks.keys where !keep.contains(request) {
            tasks.removeValue(forKey: request)?.cancel()
        }
        for request in wanted where tasks[request] == nil {
            tasks[request] = Task { [load] in
                guard !Task.isCancelled else { return }
                await load(request)
            }
        }
    }
}
