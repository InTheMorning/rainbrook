import Foundation

/// The values of one Now Playing dictionary. `artworkVersion` changes when the artwork image changes.
public struct NowPlayingValues: Equatable, Sendable {
    public var title: String
    public var artist: String
    public var album: String?
    public var isLiveStream: Bool
    public var rate: Double
    public var duration: Double?
    public var elapsed: Double?
    public var artworkVersion: Int

    public init(title: String, artist: String, album: String?, isLiveStream: Bool, rate: Double,
                duration: Double?, elapsed: Double?, artworkVersion: Int) {
        self.title = title
        self.artist = artist
        self.album = album
        self.isLiveStream = isLiveStream
        self.rate = rate
        self.duration = duration
        self.elapsed = elapsed
        self.artworkVersion = artworkVersion
    }
}

/// Energy audit item E4: the app sends the Now Playing values only when a value changes.
/// Between two sends, the system moves the time from the elapsed time and the rate of the last send.
/// So the elapsed time is a change only when it differs from that predicted time, for example after a seek.
public struct NowPlayingGate: Sendable {
    /// A difference of the elapsed time that is larger than this value is a seek.
    public static let seekToleranceSeconds = 1.5

    private var sent: NowPlayingValues?
    private var sentAt: Double = 0

    public init() {}

    /// Gives true when the app must send `values`, and then records them as sent.
    /// `now` is a monotonic time in seconds.
    public mutating func shouldSend(_ values: NowPlayingValues, at now: Double) -> Bool {
        guard let sent else { return record(values, at: now) }
        var withoutElapsed = values
        withoutElapsed.elapsed = sent.elapsed
        if withoutElapsed != sent { return record(values, at: now) }
        switch (sent.elapsed, values.elapsed) {
        case (nil, nil):
            return false
        case (let before?, let after?):
            let predicted = before + sent.rate * (now - sentAt)
            if abs(after - predicted) > Self.seekToleranceSeconds { return record(values, at: now) }
            return false
        default:
            return record(values, at: now)
        }
    }

    /// The app removed the Now Playing values. The next values are a change.
    public mutating func reset() {
        sent = nil
    }

    private mutating func record(_ values: NowPlayingValues, at now: Double) -> Bool {
        sent = values
        sentAt = now
        return true
    }
}

/// Energy audit item E4: the rule for the task that reads the HLS window each second.
public enum PlayerTicks {
    /// A track gets its time from the periodic time observer of the player, so it has no second task.
    /// A pause stops the task. **Play** reads the window again and starts the task again.
    public static func windowTaskRuns(isTrack: Bool, paused: Bool) -> Bool {
        !isTrack && !paused
    }
}
