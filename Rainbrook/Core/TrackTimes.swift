import Foundation

/// The duration and the play position of a track item. The player reads them again each second.
/// The player sets a published value only when the value changes, because each set makes the root view compute its
/// body again (operator finding 10 of 2026-12-07, the scroll stutter while a track is paused).
public struct TrackTimes: Equatable, Sendable {
    public var duration: Double?
    public var position: Double?

    public init(duration: Double?, position: Double?) {
        self.duration = duration
        self.position = position
    }

    /// A finite duration that is more than zero, or nil.
    public static func validDuration(_ duration: Double?) -> Double? {
        guard let duration, duration.isFinite, duration > 0 else { return nil }
        return duration
    }

    public static func resumePosition(_ position: Double, duration: Double?) -> Double {
        guard let duration = validDuration(duration), position >= duration else { return position }
        return 0
    }

    /// The values after one read of the item. The item duration comes first, then the duration of the queue item.
    /// A time that is not finite keeps the current position.
    public func reading(itemDuration: Double, queueDuration: Double?, currentTime: Double) -> TrackTimes {
        TrackTimes(
            duration: Self.validDuration(itemDuration) ?? Self.validDuration(queueDuration),
            position: currentTime.isFinite ? max(0, currentTime) : position
        )
    }
}
