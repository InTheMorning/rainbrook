import Foundation

/// ADR 0035 §A seek is not a stall. The caller gives time from a monotonic clock.
public struct SeekWait: Equatable, Sendable {
    /// Item 2.
    public static let graceSeconds: Double = 20
    public private(set) var seekTime: Double?
    public init() {}
    /// Starts or restarts the wait after a seek.
    public mutating func seekStarted(at now: Double) { seekTime = now }
    /// Ends the wait when audio plays.
    public mutating func audioPlayed() { seekTime = nil }
    /// Gives true while fewer than 20 seconds have passed since the seek.
    public func excusesWait(at now: Double) -> Bool {
        guard let seekTime, now.isFinite else { return false }
        return now - seekTime < Self.graceSeconds
    }
    /// Gives the seconds until the grace ends, or nil when no wait runs.
    public func remaining(at now: Double) -> Double? {
        guard let seekTime, now.isFinite else { return nil }
        return max(0, Self.graceSeconds - (now - seekTime))
    }
}
