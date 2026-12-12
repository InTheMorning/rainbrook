import Foundation
import MusicIndexFFI

/// ADR 0044 item 32: Download what you add is off by default.
public struct DownloadWhatYouAddSetting {
    public static let key = downloadWhatYouAddKey()
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var isEnabled: Bool {
        get {
            (defaults.object(forKey: Self.key) as? Bool) ?? downloadWhatYouAddDefault()
        }
        nonmutating set { defaults.set(newValue, forKey: Self.key) }
    }
}
