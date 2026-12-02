import Foundation

/// ADR 0035 §The HLS window. All values are seconds on the time line of the player item.
public struct HLSWindow: Equatable, Sendable {
    /// ADR 0035 §The HLS window item 5.
    public static let backSeconds: Double = 15

    public let start: Double
    public let liveEdge: Double
    public let targetDuration: Double
    public let bufferSetting: Double

    /// Gives nil when the range is empty or an input is invalid.
    public init?(start: Double, liveEdge: Double, targetDuration: Double, bufferSetting: Double) {
        guard start.isFinite, liveEdge.isFinite, targetDuration.isFinite, bufferSetting.isFinite,
              liveEdge > start, targetDuration > 0 else { return nil }
        self.start = start
        self.liveEdge = liveEdge
        self.targetDuration = targetDuration
        self.bufferSetting = bufferSetting
    }

    public var length: Double { liveEdge - start }
    /// Item 2: the larger of the buffer setting and three target durations, limited to the range.
    public var effectiveOffset: Double { min(max(bufferSetting, 3 * targetDuration), length) }
    /// Item 3: keeps the position at least three target durations before the live edge.
    public var latestPosition: Double { max(start, liveEdge - 3 * targetDuration) }
    /// Items 3 and 6: limits a position to the allowed part of the window.
    public func clamp(_ position: Double) -> Double {
        guard position.isFinite else { return start }
        return min(max(position, start), latestPosition)
    }
    /// Item 5: moves back 15 seconds and stops at the start of the window.
    public func backPosition(from position: Double) -> Double { clamp(position - Self.backSeconds) }
    /// Item 7: keeps the buffer setting before the live edge.
    public var goLivePosition: Double { clamp(liveEdge - effectiveOffset) }
    /// Gives the distance behind the live edge, or zero at or beyond it.
    public func distanceBehind(_ position: Double) -> Double { max(0, liveEdge - position) }
    /// Item 8: shows Go live when the distance exceeds the threshold.
    public func showsGoLive(at position: Double) -> Bool {
        distanceBehind(position) > effectiveOffset + 2 * targetDuration
    }
    /// Item 10: a position before the range needs a new player item.
    public func contains(_ position: Double) -> Bool { position.isFinite && start <= position }
}
