import Foundation

public struct EarlyCoverRows<ID: Hashable> {
    private let limit = 10
    private var rows: [ID] = []
    private var indices: [ID: Int] = [:]
    private var visible: [ID: Int] = [:]
    private var goesDown = true
    private var lastRange: ClosedRange<Int>?

    public init() {}

    public mutating func setRows(_ rows: [ID]) {
        self.rows = rows
        // An answer of a server can contain the same ID two times.
        indices = Dictionary(rows.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        visible = visible.keys.reduce(into: [:]) { $0[$1] = indices[$1] }
        lastRange = nil
    }

    public mutating func appeared(_ id: ID) {
        visible[id] = indices[id]
    }

    public mutating func disappeared(_ id: ID) {
        visible[id] = nil
    }

    /// Call this after a group of changes. A list can report its first rows from the bottom to the top, so one
    /// appear does not give the direction.
    public mutating func updateDirection() {
        guard let first = visible.values.min(), let last = visible.values.max() else {
            lastRange = nil
            return
        }
        if let lastRange {
            if last > lastRange.upperBound {
                goesDown = true
            } else if first < lastRange.lowerBound {
                goesDown = false
            }
        }
        lastRange = first...last
    }

    public var next: [ID] {
        if goesDown, let last = visible.values.max() {
            return Array(rows[(last + 1)..<min(last + 1 + limit, rows.count)])
        }
        if !goesDown, let first = visible.values.min() {
            return Array(rows[max(0, first - limit)..<first].reversed())
        }
        return []
    }
}

@MainActor
public final class EarlyCovers {
    private let load: @MainActor (CoverRequest) async -> Void
    private var requests: [CoverRequest] = []
    private var tasks: [CoverRequest: Task<Void, Never>] = [:]
    private var isConstrained: Bool?

    public init(load: @escaping @MainActor (CoverRequest) async -> Void) {
        self.load = load
    }

    deinit {
        for task in tasks.values { task.cancel() }
    }

    public func update(_ requests: [CoverRequest], isConstrained: Bool?) {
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
        let keep = Set(wanted)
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
