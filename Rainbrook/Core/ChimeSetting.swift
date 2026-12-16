import Foundation

public struct ChimeSetting {
    private let defaults: UserDefaults
    private let key = "rainbrook.chimeWhileConnecting"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var isEnabled: Bool {
        get { defaults.object(forKey: key) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: key) }
    }

    /// ADR 0021 §The chime. The chime plays only in the connecting state.
    /// dropChime: nil in the start phase, which has its chime at once. In the played phase, it is
    /// `LimitsView.chimeAllowed` of the lib model, which owns the delay and the limit of a drop (ADR 0053).
    public static func shouldPlay(state: PlaybackState, enabled: Bool, dropChime: Bool?) -> Bool {
        guard enabled, state == .connecting else { return false }
        return dropChime ?? true
    }
}
