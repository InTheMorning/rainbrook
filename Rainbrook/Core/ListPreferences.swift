import Foundation
import MusicIndexFFI
import Observation

/// ADR 0046 item 15: keeps the sort, view and release filter on the phone.
public struct ListPreferences {
    static let selectionsKey = "rainbrook.lists.selections"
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

    public func show(for list: ListID) -> ReleaseShow {
        guard list == .releases, let value = defaults.string(forKey: key(list, "show")),
              let show = ReleaseShow(rawValue: value) else { return .all }
        return show
    }

    public func setShow(_ show: ReleaseShow, for list: ListID) {
        guard list == .releases else { return }
        defaults.set(show.rawValue, forKey: key(list, "show"))
    }

    public var liveSegment: LiveSegment? {
        switch defaults.string(forKey: "rainbrook.live.segment") {
        case "myStations": .myStations
        case "music": .music
        case "podcasts": .podcasts
        default: nil
        }
    }

    public func setLiveSegment(_ segment: LiveSegment) {
        let value: String
        switch segment {
        case .myStations: value = "myStations"
        case .music: value = "music"
        case .podcasts: value = "podcasts"
        }
        defaults.set(value, forKey: "rainbrook.live.segment")
    }

    /// ADR 0058 item 76: no stored segment leaves the first selection to the crate.
    public func liveSegmentEvent(nowMs: UInt64, unixSecs: Int64) -> LiveTabEvent? {
        liveSegment.map { .segment(segment: $0, nowMs: nowMs, unixSecs: unixSecs) }
    }

    /// The stored key of the Library view of `list`.
    public static func viewKey(for list: ListID) -> String {
        "rainbrook.list.\(list.rawValue).view"
    }

    func readSelections() -> ListSelections {
        readListSelections(json: defaults.data(forKey: Self.selectionsKey), browseLayout: .tiles)
    }

    func writeSelections(_ selections: ListSelections) {
        defaults.set(selections.write(), forKey: Self.selectionsKey)
    }

    private func key(_ list: ListID, _ setting: String) -> String {
        "rainbrook.list.\(list.rawValue).\(setting)"
    }
}

@MainActor @Observable
public final class PhoneListPreferences {
    public static let shared = PhoneListPreferences()

    public private(set) var selections: ListSelections
    private let preferences: ListPreferences
    private let updates: ValueUpdates<ListSelections>

    public init(defaults: UserDefaults = .standard) {
        let preferences = ListPreferences(defaults: defaults)
        let selections = preferences.readSelections()
        self.preferences = preferences
        self.selections = selections
        updates = ValueUpdates(selections)
    }

    public func selectSort(_ sort: ListSort, for list: PhoneList) {
        save(selections.selectSort(list: list, sort: sort))
    }

    public func selectLayout(_ layout: ListLayout, for list: PhoneList) {
        save(selections.selectLayout(list: list, layout: layout))
    }

    func subscription() -> (ListSelections, AsyncStream<ListSelections>) {
        updates.subscription()
    }

    private func save(_ next: ListSelections) {
        guard next != selections else { return }
        preferences.writeSelections(next)
        selections = next
        updates.send(next)
    }
}
