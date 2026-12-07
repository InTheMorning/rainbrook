import Foundation

public enum QueueEndAction: String, CaseIterable, Sendable {
    case stop, playStation, repeatContext

    public var label: String {
        switch self {
        case .stop: "Stop"
        case .playStation: "Play selected station"
        case .repeatContext: "Repeat"
        }
    }
}

/// ADR 0034 §The end of the queue: stores the selection and moves the earlier switch value.
public struct QueueSettings {
    public static let endActionKey = "rainbrook.queue.endAction"
    public static let thenPlayStationKey = "rainbrook.queue.thenPlayStation"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var endAction: QueueEndAction {
        get {
            if defaults.object(forKey: Self.endActionKey) != nil {
                return defaults.string(forKey: Self.endActionKey).flatMap(QueueEndAction.init(rawValue:)) ?? .stop
            }
            let action: QueueEndAction = defaults.bool(forKey: Self.thenPlayStationKey) ? .playStation : .stop
            defaults.set(action.rawValue, forKey: Self.endActionKey)
            defaults.removeObject(forKey: Self.thenPlayStationKey)
            return action
        }
        nonmutating set { defaults.set(newValue.rawValue, forKey: Self.endActionKey) }
    }
}
