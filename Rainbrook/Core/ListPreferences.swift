import Foundation

/// ADR 0044 item 14: keeps the sort and the view of each list on the phone.
public struct ListPreferences {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func sort(for list: ListID) -> ListSort {
        guard let value = defaults.string(forKey: key(list, "sort")),
              let sort = ListSort(rawValue: value), list.sorts.contains(sort) else {
            return list.sorts[0]
        }
        return sort
    }

    public func setSort(_ sort: ListSort, for list: ListID) {
        defaults.set(sort.rawValue, forKey: key(list, "sort"))
    }

    public func view(for list: ListID) -> ListView {
        guard let value = defaults.string(forKey: key(list, "view")),
              let view = ListView(rawValue: value) else { return list.defaultView }
        return view
    }

    public func setView(_ view: ListView, for list: ListID) {
        defaults.set(view.rawValue, forKey: key(list, "view"))
    }

    private func key(_ list: ListID, _ setting: String) -> String {
        "rainbrook.list.\(list.rawValue).\(setting)"
    }
}
