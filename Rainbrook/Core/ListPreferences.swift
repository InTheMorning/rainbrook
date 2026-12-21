import Foundation
import MusicIndexFFI

/// ADR 0046 item 15: keeps the sort, view and release filter on the phone.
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

    /// The stored key of the view of `list`. Library and the browse tabs of Search read the same key (ADR 0050 item 9).
    public static func viewKey(for list: ListID) -> String {
        "rainbrook.list.\(list.rawValue).view"
    }

    private func key(_ list: ListID, _ setting: String) -> String {
        "rainbrook.list.\(list.rawValue).\(setting)"
    }
}
