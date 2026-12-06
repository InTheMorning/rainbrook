import Foundation

/// ADR 0044 item 32: Download what you add is off by default.
public struct DownloadWhatYouAddSetting {
    public static let key = "rainbrook.downloads.downloadWhatYouAdd"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var isEnabled: Bool {
        get { defaults.bool(forKey: Self.key) }
        nonmutating set { defaults.set(newValue, forKey: Self.key) }
    }
}
