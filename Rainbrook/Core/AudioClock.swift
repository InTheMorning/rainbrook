import Foundation

/// ADR 0035 §Pause and Stop and §The HLS window, and ADR 0036 §The minimum play time and §Manual boost:
/// a time in seconds that moves only with the audio. A pause stops it. A seek moves it by the distance of the seek.
///
/// The app gives each display state, value end and relay payload a time on this clock: the time when its audio plays.
/// So a pause or a seek moves each waiting time with the audio. The caller gives the monotonic time of the phone.
public struct AudioClock: Equatable, Sendable {
    /// The seconds to subtract from the monotonic time.
    public private(set) var offset: Double = 0
    /// The monotonic time of the pause, or nil when the clock moves.
    public private(set) var pausedAt: Double?
    /// The count of seeks and new items after a pause. A change drops the boost candidate (ADR 0036 §The trigger).
    public private(set) var jumpCount = 0
    /// The count of new items after a pause. A change moves each waiting time to its live time.
    public private(set) var lostCount = 0

    public init() {}

    public var isPaused: Bool { pausedAt != nil }

    /// The audio time at the monotonic time `uptime`. During a pause, it is the time of the pause.
    public func time(at uptime: Double) -> Double {
        (pausedAt ?? uptime) - offset
    }

    /// Stops the clock. A second pause does nothing.
    public mutating func pause(at uptime: Double) {
        guard pausedAt == nil else { return }
        pausedAt = uptime
    }

    /// Starts the clock again at the time of the pause. With no pause, it does nothing.
    public mutating func resume(at uptime: Double) {
        guard let pausedAt else { return }
        offset += uptime - pausedAt
        self.pausedAt = nil
    }

    /// A seek moves the play position by `distance` seconds. The value is negative for a seek back.
    /// After a seek back of 15 s, a waiting time comes 15 s later. After a seek forward, it comes sooner.
    public mutating func jump(by distance: Double) {
        guard distance.isFinite else { return }
        offset -= distance
        jumpCount += 1
    }

    /// A new item after a pause plays at the start offset of ADR 0020, as at the first Play.
    /// So the clock goes back to the monotonic time, with no offset and no pause.
    /// Each waiting time then changes to its live time: the monotonic time of its arrival plus its delay.
    public mutating func positionLost() {
        offset = 0
        pausedAt = nil
        jumpCount += 1
        lostCount += 1
    }
}
