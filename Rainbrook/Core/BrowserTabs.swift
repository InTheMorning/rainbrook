import Foundation

/// Keeps the selected tab for the browser (ADR 0037 §The tabs).
public struct BrowserTabs: Equatable, Sendable {
    public enum Tab: String, CaseIterable, Sendable {
        case live
        case library
        case playlists
        case search
    }

    /// ADR 0037 §The tabs item 1: **Live** is the start tab.
    public private(set) var selected: Tab = .live

    public init() {}

    /// Returns true when the caller must return the selected tab to its root (ADR 0037 §The tabs item 4).
    public mutating func select(_ tab: Tab) -> Bool {
        guard selected == tab else {
            selected = tab
            return false
        }
        return true
    }
}
