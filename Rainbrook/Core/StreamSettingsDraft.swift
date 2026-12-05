import Foundation

public struct StreamSettingsDraft: Equatable, Sendable {
    public var thenPlayStation: Bool
    public var chimeEnabled: Bool
    public var dailyLimit: DailyLimit
    /// ADR 0020 §Stream quality: the Settings choice for the HLS variant.
    public var streamQuality: StreamQuality
    /// ADR 0020 §The HLS live offset: the Settings choice for the HLS buffer.
    public var hlsBuffer: HLSBuffer
    public var boostEnabled: Bool
    public var boostAmountText: String
    public var boostMessage: String
    public var boostSenderName: String
    public var boostAppName: String
    public var boostMinimumPlaySecondsText: String
    public let savedThenPlayStation: Bool
    public let savedChimeEnabled: Bool
    public let savedDailyLimit: DailyLimit
    public let savedStreamQuality: StreamQuality
    public let savedHLSBuffer: HLSBuffer
    public let savedBoostEnabled: Bool
    public let savedBoostAmountText: String
    public let savedBoostMessage: String
    public let savedBoostSenderName: String
    public let savedBoostAppName: String
    public let savedBoostMinimumPlaySecondsText: String
    public var liveBlocks: LiveBlockSelection
    public let savedLiveBlocks: LiveBlockSelection
    public var stationsAndLiveItems: Bool
    public var oncePerSongEachDay: Bool
    public var episodesWithoutSongs: Bool
    public let savedStationsAndLiveItems: Bool
    public let savedOncePerSongEachDay: Bool
    public let savedEpisodesWithoutSongs: Bool

    public init(
        chimeEnabled: Bool, dailyLimit: DailyLimit, streamQuality: StreamQuality, hlsBuffer: HLSBuffer = .seconds30,
        boostEnabled: Bool, boostAmountText: String, boostMessage: String,
        boostSenderName: String, boostAppName: String, boostMinimumPlaySecondsText: String,
        liveBlocks: LiveBlockSelection = .defaults,
        stationsAndLiveItems: Bool = true, oncePerSongEachDay: Bool = true, episodesWithoutSongs: Bool = false,
        thenPlayStation: Bool = false
    ) {
        self.thenPlayStation = thenPlayStation
        self.savedThenPlayStation = thenPlayStation
        self.chimeEnabled = chimeEnabled
        self.dailyLimit = dailyLimit
        self.streamQuality = streamQuality
        self.hlsBuffer = hlsBuffer
        self.boostEnabled = boostEnabled
        self.boostAmountText = boostAmountText
        self.boostMessage = boostMessage
        self.boostSenderName = boostSenderName
        self.boostAppName = boostAppName
        self.boostMinimumPlaySecondsText = boostMinimumPlaySecondsText
        self.savedChimeEnabled = chimeEnabled
        self.savedDailyLimit = dailyLimit
        self.savedStreamQuality = streamQuality
        self.savedHLSBuffer = hlsBuffer
        self.savedBoostEnabled = boostEnabled
        self.savedBoostAmountText = boostAmountText
        self.savedBoostMessage = boostMessage
        self.savedBoostSenderName = boostSenderName
        self.savedBoostAppName = boostAppName
        self.savedBoostMinimumPlaySecondsText = boostMinimumPlaySecondsText
        self.liveBlocks = liveBlocks
        self.savedLiveBlocks = liveBlocks
        self.stationsAndLiveItems = stationsAndLiveItems
        self.oncePerSongEachDay = oncePerSongEachDay
        self.episodesWithoutSongs = episodesWithoutSongs
        self.savedStationsAndLiveItems = stationsAndLiveItems
        self.savedOncePerSongEachDay = oncePerSongEachDay
        self.savedEpisodesWithoutSongs = episodesWithoutSongs
    }

    /// The value is no while the boost amount text, or the minimum play time text, is not correct.
    /// Else a change of any boost value, the stream quality or the HLS buffer makes the value yes.
    public var canSave: Bool {
        guard BoostSettings.parseAmount(boostAmountText) != nil,
              BoostSettings.parseMinimumPlaySeconds(boostMinimumPlaySecondsText) != nil else {
            return false
        }
        return thenPlayStation != savedThenPlayStation
            || chimeEnabled != savedChimeEnabled
            || dailyLimit != savedDailyLimit
            || streamQuality != savedStreamQuality
            || hlsBuffer != savedHLSBuffer
            || boostEnabled != savedBoostEnabled
            || boostAmountText != savedBoostAmountText
            || boostMessage != savedBoostMessage
            || boostSenderName != savedBoostSenderName
            || boostAppName != savedBoostAppName
            || boostMinimumPlaySecondsText != savedBoostMinimumPlaySecondsText
            || liveBlocks != savedLiveBlocks
            || stationsAndLiveItems != savedStationsAndLiveItems
            || oncePerSongEachDay != savedOncePerSongEachDay
            || episodesWithoutSongs != savedEpisodesWithoutSongs
    }
}
