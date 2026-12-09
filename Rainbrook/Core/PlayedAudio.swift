import Foundation

/// ADR 0047 §Auto-boost of an on-demand item: audio that played in one play of one item.
public struct PlayedAudio: Equatable, Sendable {
    /// The largest step between positions that counts as play.
    public static let maximumStepSeconds: Double = 5

    public let itemID: UUID
    public let durationSeconds: Double?
    /// The seconds of audio that played in this play.
    public private(set) var playedSeconds: Double = 0
    /// True after `takeBoostMoment` gives true.
    public private(set) var boosted = false

    private var lastPosition: Double?
    private var isPlaying = false

    /// Starts a play with a count of zero (ADR 0047 §Auto-boost of an on-demand item, item 7).
    public init(itemID: UUID, durationSeconds: Double?) {
        self.itemID = itemID
        self.durationSeconds = durationSeconds
    }

    /// Starts counting from the current position during play (ADR 0047 §Auto-boost of an on-demand item, item 8).
    public mutating func resume(at position: Double) {
        guard position.isFinite else { return }
        lastPosition = position
        isPlaying = true
    }

    /// Adds a valid position step while the player plays (ADR 0047 §Auto-boost of an on-demand item, item 1).
    public mutating func played(to position: Double) {
        guard position.isFinite else { return }
        if isPlaying, let lastPosition {
            addStep(from: lastPosition, to: position)
        }
        lastPosition = position
    }

    /// Stops counting and keeps the play count (ADR 0047 §Auto-boost of an on-demand item, item 8).
    public mutating func pause() {
        isPlaying = false
        lastPosition = nil
    }

    /// Sets a new position without adding time (ADR 0047 §Auto-boost of an on-demand item, item 1).
    public mutating func seek(to position: Double) {
        guard position.isFinite else { return }
        if isPlaying {
            lastPosition = position
        }
    }

    /// Adds the final valid step and stops the play (ADR 0047 §Auto-boost of an on-demand item, item 6).
    public mutating func ended() {
        if isPlaying, let lastPosition, let durationSeconds, durationSeconds.isFinite {
            addStep(from: lastPosition, to: durationSeconds)
        }
        pause()
    }

    /// Gives the smaller of the setting and the duration (ADR 0047 §Auto-boost of an on-demand item, item 6).
    public func thresholdSeconds(minimumPlaySeconds: Int) -> Double {
        let minimum = Double(max(0, minimumPlaySeconds))
        guard let durationSeconds, durationSeconds.isFinite else { return minimum }
        return min(minimum, max(0, durationSeconds))
    }

    /// Gives true once when the count reaches the threshold (ADR 0047 §Auto-boost of an on-demand item, items 6 and 7).
    public mutating func takeBoostMoment(minimumPlaySeconds: Int) -> Bool {
        guard !boosted, playedSeconds >= thresholdSeconds(minimumPlaySeconds: minimumPlaySeconds) else {
            return false
        }
        boosted = true
        return true
    }

    private mutating func addStep(from start: Double, to end: Double) {
        let step = end - start
        guard step > 0, step <= Self.maximumStepSeconds else { return }
        playedSeconds += step
    }
}
