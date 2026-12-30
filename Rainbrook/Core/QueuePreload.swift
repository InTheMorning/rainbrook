import Foundation
import MusicIndexFFI

/// ADR 0034 §The preload of the next item: selects the item to preload and the time of the preload.
public enum QueuePreload {
    /// The preload starts only in this last part of the current item.
    public static let windowSeconds = 30.0
    /// In this last part, the preload starts also when the current item is not fully loaded.
    public static let lateSeconds = 10.0
    /// The audio that the player loads of the next item before the track change.
    public static let forwardBufferSeconds = 10.0
    /// The loaded audio can end a short time before the duration of the item.
    static let loadedToleranceSeconds = 1.0

    /// Gives the item that plays after the current item, or nil when the queue ends or a station starts.
    /// The function reads a copy, so the queue does not change. The stored form of a queue does not have the explicit
    /// setting, so the copy gets it here.
    public static func nextItem(
        in queue: PlaybackQueue, endAction: QueueEndAction, hasStation: Bool, showExplicit: Bool
    ) -> QueueItem? {
        let copy = PlaybackQueue.read(bytes: queue.toJson())
        _ = copy.update(event: .explicitItems(show: showExplicit, playing: false))
        guard case .play(let item) = copy.update(event: .next(endAction: endAction, hasStation: hasStation)) else {
            return nil
        }
        return item
    }

    /// musicindex ADR 0176 R-AUDIOCACHE-4 item 2 gives the two conditions that start the cache load.
    public static func startsEarlyLoad(position: Double, duration: Double?, isFullyLoaded: Bool) -> Bool {
        if isFullyLoaded { return true }
        guard let duration, duration.isFinite, position.isFinite else { return false }
        let remaining = duration - position
        return remaining > 0 && remaining <= 60
    }

    /// The current item loads first, so that the preload does not take its network capacity.
    public static func starts(position: Double, duration: Double?, bufferedAhead: Double) -> Bool {
        guard let duration, duration.isFinite, position.isFinite else { return false }
        let remaining = duration - position
        guard remaining > 0, remaining <= windowSeconds else { return false }
        return remaining <= lateSeconds || bufferedAhead >= remaining - loadedToleranceSeconds
    }
}
