import Foundation
import MusicIndexFFI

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
            let stored = defaults.object(forKey: Self.endActionKey).map { ($0 as? String) ?? "" }
            let setting = queueEndActionSetting(
                stored: stored, thenPlayStation: defaults.bool(forKey: Self.thenPlayStationKey)
            )
            if let text = setting.write { defaults.set(text, forKey: Self.endActionKey) }
            if setting.removeThenPlayStation { defaults.removeObject(forKey: Self.thenPlayStationKey) }
            return setting.action
        }
        nonmutating set { defaults.set(queueEndActionText(action: newValue), forKey: Self.endActionKey) }
    }
}
