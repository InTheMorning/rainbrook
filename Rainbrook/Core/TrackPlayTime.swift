import MusicIndexFFI

/// Measures the audio between playback positions in one continuous part of a track.
public struct TrackPlayTime {
    private var trackGuid: String?
    private var sentPositionMs: UInt64?
    private var lastPositionMs: UInt64?

    public init() {}

    public mutating func start(trackGuid: String?, position: Double) {
        guard self.trackGuid == nil, let trackGuid, !trackGuid.isEmpty else { return }
        self.trackGuid = trackGuid
        sentPositionMs = Self.milliseconds(position)
        lastPositionMs = sentPositionMs
    }

    public mutating func sample(position: Double, duration: Double?) -> LibraryEvent? {
        report(position: position, duration: duration, minimumMs: 5_000)
    }

    public mutating func finish(position: Double?, duration: Double?) -> LibraryEvent? {
        defer { self = Self() }
        return report(position: position, duration: duration, minimumMs: 1)
    }

    private mutating func report(position: Double?, duration: Double?, minimumMs: UInt64) -> LibraryEvent? {
        guard let trackGuid else { return nil }
        if let positionMs = position.flatMap(Self.milliseconds) {
            if lastPositionMs.map({ positionMs < $0 }) ?? true { sentPositionMs = positionMs }
            lastPositionMs = positionMs
        }
        guard let lastPositionMs, let sentPositionMs else { return nil }
        let playedMs = lastPositionMs - sentPositionMs
        guard playedMs >= minimumMs else { return nil }
        self.sentPositionMs = lastPositionMs
        return .played(trackGuid: trackGuid, playedMs: playedMs, durationMs: duration.flatMap(Self.milliseconds))
    }

    private static func milliseconds(_ seconds: Double) -> UInt64? {
        guard seconds >= 0 else { return nil }
        return UInt64(exactly: (seconds * 1_000).rounded())
    }
}
