import Foundation
import MusicIndexFFI

/// ADR 0036 §Settings: the auto-boost settings stored in `UserDefaults`.
public struct BoostSettings {
    /// The correct range of the boost amount, in sats.
    public static let amountRange = 1...100_000
    /// The default boost amount, in sats.
    public static let defaultAmountSats = 100
    /// The maximum length of the boost message, in characters.
    public static let maxMessageLength = 200
    /// The maximum length of the sender name and the app name, in characters.
    public static let maxNameLength = 64
    /// The default app name.
    public static let defaultAppName = "Rainbrook"
    /// The correct range of the minimum play time, in seconds. ADR 0036 §The minimum play time.
    public static let minimumPlaySecondsRange = 0...600
    /// The default minimum play time, in seconds. The value 0 turns off the check.
    public static let defaultMinimumPlaySeconds = 60

    private let defaults: UserDefaults
    private let isEnabledKey = "rainbrook.autoBoost.isEnabled"
    private let amountSatsKey = "rainbrook.autoBoost.amountSats"
    private let messageKey = "rainbrook.autoBoost.message"
    private let senderNameKey = "rainbrook.autoBoost.senderName"
    private let appNameKey = "rainbrook.autoBoost.appName"
    private let minimumPlaySecondsKey = "rainbrook.autoBoost.minimumPlaySeconds"
    private let liveMusicKey = "rainbrook.autoBoost.liveBlocks.music"
    private let liveChapterKey = "rainbrook.autoBoost.liveBlocks.chapter"
    private let livePodcastKey = "rainbrook.autoBoost.liveBlocks.podcast"
    private let liveOtherKey = "rainbrook.autoBoost.liveBlocks.other"
    private let stationsAndLiveItemsKey = "rainbrook.autoBoost.stationsAndLiveItems"
    private let oncePerSongEachDayKey = "rainbrook.autoBoost.oncePerSongEachDay"
    private let episodesWithoutSongsKey = "rainbrook.autoBoost.episodesWithoutSongs"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// True when auto-boost is on. The default is false.
    public var isEnabled: Bool {
        get { defaults.object(forKey: isEnabledKey) as? Bool ?? false }
        nonmutating set { defaults.set(newValue, forKey: isEnabledKey) }
    }

    /// The boost amount for each track, in sats. The default is 100.
    /// A stored value that is not in `amountRange` gives the default.
    public var amountSats: Int {
        get {
            guard let stored = defaults.object(forKey: amountSatsKey) as? Int,
                  Self.amountRange.contains(stored) else {
                return Self.defaultAmountSats
            }
            return stored
        }
        nonmutating set { defaults.set(newValue, forKey: amountSatsKey) }
    }

    /// The message of each auto-boost. The default is empty.
    /// The setter cuts the text to `maxMessageLength` characters.
    public var message: String {
        get { defaults.string(forKey: messageKey) ?? "" }
        nonmutating set {
            defaults.set(String(newValue.prefix(Self.maxMessageLength)), forKey: messageKey)
        }
    }

    /// The sender name in each boost. The default is empty.
    /// The setter cuts the text to `maxNameLength` characters.
    public var senderName: String {
        get { defaults.string(forKey: senderNameKey) ?? "" }
        nonmutating set {
            defaults.set(String(newValue.prefix(Self.maxNameLength)), forKey: senderNameKey)
        }
    }

    /// ADR 0040 item 17: the App name field keeps the stored text.
    public var storedAppName: String {
        defaults.string(forKey: appNameKey) ?? Self.defaultAppName
    }

    /// ADR 0036 §Settings: an empty app name gives the default when a boost is sent.
    public var appName: String {
        get {
            let trimmed = storedAppName.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? Self.defaultAppName : trimmed
        }
        nonmutating set {
            defaults.set(String(newValue.prefix(Self.maxNameLength)), forKey: appNameKey)
        }
    }

    /// A whole number in `amountRange`, after trimming white space. Else nil.
    public static func parseAmount(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed), amountRange.contains(value) else {
            return nil
        }
        return value
    }

    /// The minimum play time for an auto-boost, in seconds. The default is 60.
    /// A stored value that is not in `minimumPlaySecondsRange` gives the default.
    /// ADR 0036 §The minimum play time.
    public var minimumPlaySeconds: Int {
        get {
            guard let stored = defaults.object(forKey: minimumPlaySecondsKey) as? Int,
                  Self.minimumPlaySecondsRange.contains(stored) else {
                return Self.defaultMinimumPlaySeconds
            }
            return stored
        }
        nonmutating set { defaults.set(newValue, forKey: minimumPlaySecondsKey) }
    }

    /// ADR 0038 rule 9: the selected Socket.IO block types.
    public var liveBlocks: RelayBlockSelection {
        get {
            // The binding gives the default selection (musicindex-ffi `RelayBlockSelection`).
            let initial = RelayBlockSelection()
            return RelayBlockSelection(
                music: defaults.object(forKey: liveMusicKey) as? Bool ?? initial.music,
                chapter: defaults.object(forKey: liveChapterKey) as? Bool ?? initial.chapter,
                podcast: defaults.object(forKey: livePodcastKey) as? Bool ?? initial.podcast,
                other: defaults.object(forKey: liveOtherKey) as? Bool ?? initial.other
            )
        }
        nonmutating set {
            defaults.set(newValue.music, forKey: liveMusicKey)
            defaults.set(newValue.chapter, forKey: liveChapterKey)
            defaults.set(newValue.podcast, forKey: livePodcastKey)
            defaults.set(newValue.other, forKey: liveOtherKey)
        }
    }

    /// ADR 0036 §Where auto-boost applies: the default scope for stations and live items is on.
    public var stationsAndLiveItems: Bool {
        get { defaults.object(forKey: stationsAndLiveItemsKey) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: stationsAndLiveItemsKey) }
    }

    /// ADR 0036 §Where auto-boost applies: the daily song check is on by default.
    public var oncePerSongEachDay: Bool {
        get { defaults.object(forKey: oncePerSongEachDayKey) as? Bool ?? true }
        nonmutating set { defaults.set(newValue, forKey: oncePerSongEachDayKey) }
    }

    /// ADR 0036 §Where auto-boost applies: episodes without songs are off by default.
    public var episodesWithoutSongs: Bool {
        get { defaults.object(forKey: episodesWithoutSongsKey) as? Bool ?? false }
        nonmutating set { defaults.set(newValue, forKey: episodesWithoutSongsKey) }
    }

    /// A whole number in `minimumPlaySecondsRange`, after trimming white space. Else nil.
    public static func parseMinimumPlaySeconds(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Int(trimmed), minimumPlaySecondsRange.contains(value) else {
            return nil
        }
        return value
    }
}
