import Foundation

/// ADR 0044 items 17, 18 and 24: the selection of selectable list rows.
public struct ListSelection: Equatable, Sendable {
    public private(set) var isActive = false
    public private(set) var selected: Set<String> = []

    public init() {}

    public mutating func start() {
        isActive = true
    }

    public mutating func end() {
        isActive = false
        selected.removeAll()
    }

    public mutating func toggle(_ id: String, selectable: Set<String>) {
        guard isActive, selectable.contains(id) else { return }
        if !selected.insert(id).inserted {
            selected.remove(id)
        }
    }

    /// musicindex ADR 0171 R-QUEUESELECT-1 item 6: a row that is no longer in its section leaves the selection.
    public mutating func keep(_ ids: [String]) {
        selected.formIntersection(ids)
    }

    public func toggleAllTitle(selectable: Set<String>) -> String {
        allSelected(selectable) ? appText("Clear", context: "selection") : appText("Select all")
    }

    public mutating func toggleAll(selectable: Set<String>) {
        guard isActive else { return }
        selected = allSelected(selectable) ? [] : selectable
    }

    private func allSelected(_ selectable: Set<String>) -> Bool {
        !selectable.isEmpty && selectable.isSubset(of: selected)
    }
}
