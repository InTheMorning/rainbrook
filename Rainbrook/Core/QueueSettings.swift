import Foundation

/// ADR 0034 §The end of the queue item 2: stores the station selection.
public struct QueueSettings {
    public static let thenPlayStationKey = "rainbrook.queue.thenPlayStation"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var thenPlayStation: Bool {
        get { defaults.bool(forKey: Self.thenPlayStationKey) }
        nonmutating set { defaults.set(newValue, forKey: Self.thenPlayStationKey) }
    }
}
