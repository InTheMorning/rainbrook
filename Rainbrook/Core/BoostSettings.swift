import Foundation
import MusicIndexFFI

/// ADR 0047 §Settings: the boost settings stored in `UserDefaults`.
public struct BoostSettings {
    /// The correct range of the boost amount, in sats.
    public static let amountRange = Int(boostAmountRange().minimum)...Int(boostAmountRange().maximum)
    /// The default boost amount, in sats.
    public static let defaultAmountSats = Int(boostSettingsConstants().defaultAmountSats)
    /// The maximum length of the boost message, in characters.
    public static let maxMessageLength = Int(boostSettingsConstants().maxMessageLength)
    /// The maximum length of the sender name, in characters.
    public static let maxNameLength = Int(boostSettingsConstants().maxNameLength)
    /// musicindex ADR 0145 R-ABOUT-5 item 4: each boost sends this app name. The listener cannot change it.
    public static let defaultAppName = boostDefaultAppName()
    /// The correct range of the minimum play time, in seconds. ADR 0047 §The minimum play time.
    public static let minimumPlaySecondsRange = Int(boostSettingsConstants().minimumPlaySecondsMinimum)...Int(boostSettingsConstants().minimumPlaySecondsMaximum)
    /// The default minimum play time, in seconds. The value 0 turns off the check.
    public static let defaultMinimumPlaySeconds = Int(boostSettingsConstants().defaultMinimumPlaySeconds)

    private let defaults: UserDefaults
    private let isEnabledKey = "rainbrook.autoBoost.isEnabled"
    private let amountSatsKey = "rainbrook.autoBoost.amountSats"
    private let messageKey = "rainbrook.autoBoost.message"
    private let senderNameKey = "rainbrook.autoBoost.senderName"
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

    /// An auto-boost sends the stored texts and the version of the app (ADR 0047 §The payment).
    public func sender(appVersion: String?) -> BoostSender {
        Self.sender(message: message, senderName: senderName, appVersion: appVersion)
    }

    /// A manual boost sends the message and the name of the boost sheet. An empty name gives a boost with no sender
    /// name, also when a stored name exists (musicindex ADR 0145 R-ABOUT-5 items 9 and 10).
    public static func sender(message: String, senderName: String, appVersion: String?) -> BoostSender {
        BoostSender(message: nonblank(boostCutMessage(text: message)),
                    senderName: nonblank(boostCutName(text: senderName)), appName: defaultAppName,
                    appVersion: appVersion)
    }

    /// The binding normalizes blank record texts but exposes no separate normalization function.
    private static func nonblank(_ text: String) -> String? {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }

    /// True when auto-boost is on. The default is false.
    public var isEnabled: Bool {
        get { defaults.object(forKey: isEnabledKey) as? Bool ?? boostSettingsConstants().defaultEnabled }
        nonmutating set { defaults.set(newValue, forKey: isEnabledKey) }
    }

    /// The boost amount for each track, in sats. The default is 100.
    /// A stored value that is not in `amountRange` gives the default.
    public var amountSats: Int {
        get {
            Int(boostStoredAmountSats(stored: (defaults.object(forKey: amountSatsKey) as? Int).map(Int64.init)))
        }
        nonmutating set { defaults.set(newValue, forKey: amountSatsKey) }
    }

    /// The message of each auto-boost. The default is empty.
    /// The setter cuts the text to `maxMessageLength` characters.
    public var message: String {
        get { defaults.string(forKey: messageKey) ?? "" }
        nonmutating set {
            defaults.set(boostCutMessage(text: newValue), forKey: messageKey)
        }
    }

    /// The default sender name of each boost, automatic and manual. It is empty at first. Its key keeps the word
    /// "autoBoost", because the storage key does not change (musicindex ADR 0145 R-ABOUT-5 items 6 and 11).
    /// The setter cuts the text to `maxNameLength` characters.
    public var senderName: String {
        get { defaults.string(forKey: senderNameKey) ?? "" }
        nonmutating set {
            defaults.set(boostCutName(text: newValue), forKey: senderNameKey)
        }
    }

    /// The key of the App name setting that musicindex ADR 0145 R-ABOUT-6 removed.
    static let removedAppNameKey = "rainbrook.autoBoost.appName"

    /// musicindex ADR 0145 R-ABOUT-5 item 5: delete the stored app name of an earlier version. The app calls this
    /// once at the start.
    public func removeStoredAppName() {
        if defaults.object(forKey: Self.removedAppNameKey) != nil {
            defaults.removeObject(forKey: Self.removedAppNameKey)
        }
    }

    /// The minimum play time for an auto-boost, in seconds. The default is 60.
    /// A stored value that is not in `minimumPlaySecondsRange` gives the default.
    /// ADR 0047 §The minimum play time.
    public var minimumPlaySeconds: Int {
        get {
            Int(boostStoredMinimumPlaySeconds(
                stored: (defaults.object(forKey: minimumPlaySecondsKey) as? Int).map(Int64.init)
            ))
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

    /// ADR 0047 §Where auto-boost applies: the default scope for stations and live items is on.
    public var stationsAndLiveItems: Bool {
        get { defaults.object(forKey: stationsAndLiveItemsKey) as? Bool ?? boostSettingsConstants().defaultStationsAndLiveItems }
        nonmutating set { defaults.set(newValue, forKey: stationsAndLiveItemsKey) }
    }

    /// ADR 0047 §Where auto-boost applies: the daily song check is on by default.
    public var oncePerSongEachDay: Bool {
        get { defaults.object(forKey: oncePerSongEachDayKey) as? Bool ?? boostSettingsConstants().defaultOncePerSongEachDay }
        nonmutating set { defaults.set(newValue, forKey: oncePerSongEachDayKey) }
    }

    /// ADR 0047 §Where auto-boost applies: episodes without songs are off by default.
    public var episodesWithoutSongs: Bool {
        get { defaults.object(forKey: episodesWithoutSongsKey) as? Bool ?? boostSettingsConstants().defaultEpisodesWithoutSongs }
        nonmutating set { defaults.set(newValue, forKey: episodesWithoutSongsKey) }
    }
}
