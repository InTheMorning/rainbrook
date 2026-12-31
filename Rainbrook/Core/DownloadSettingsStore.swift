import Foundation
import MusicIndexFFI

public struct DownloadSettingsStore {
    private static let musicAutoDownloadKey = downloadWhatYouAddKey()
    private static let musicWiFiOnlyKey = "downloadMusicWiFiOnly"
    private static let podcastAutoDownloadKey = "downloadPodcastsAutomatically"
    private static let podcastWiFiOnlyKey = "downloadPodcastsWiFiOnly"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public var settings: DownloadSettings {
        get {
            var settings = defaultDownloadSettings()
            settings.music.autoDownload = (defaults.object(forKey: Self.musicAutoDownloadKey) as? Bool)
                ?? settings.music.autoDownload
            settings.music.wifiOnly = (defaults.object(forKey: Self.musicWiFiOnlyKey) as? Bool)
                ?? settings.music.wifiOnly
            settings.podcasts.autoDownload = (defaults.object(forKey: Self.podcastAutoDownloadKey) as? Bool)
                ?? settings.podcasts.autoDownload
            settings.podcasts.wifiOnly = (defaults.object(forKey: Self.podcastWiFiOnlyKey) as? Bool)
                ?? settings.podcasts.wifiOnly
            return settings
        }
        nonmutating set {
            defaults.set(newValue.music.autoDownload, forKey: Self.musicAutoDownloadKey)
            defaults.set(newValue.music.wifiOnly, forKey: Self.musicWiFiOnlyKey)
            defaults.set(newValue.podcasts.autoDownload, forKey: Self.podcastAutoDownloadKey)
            defaults.set(newValue.podcasts.wifiOnly, forKey: Self.podcastWiFiOnlyKey)
        }
    }
}
