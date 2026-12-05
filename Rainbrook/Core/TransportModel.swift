import Foundation

/// ADR 0035: controls and lock screen commands for each source.
public struct TransportModel: Equatable, Sendable {
    public enum Source: Equatable, Sendable { case icecastStation, hlsStation, track }
    public enum MainControl: Equatable, Sendable { case play, pause, stop }
    public enum LockCommand: Hashable, Sendable, CaseIterable {
        case play, pause, stop, togglePlayPause, skipBackward, skipForward
        case nextTrack, previousTrack, changePlaybackPosition
    }

    /// ADR 0035 §The sources: the Previous and Next actions.
    public enum PreviousNext: Equatable, Sendable {
        case queueTracks
        case backOnly
        case none
    }

    /// ADR 0035 §The sources: the seek range.
    public enum SeekRange: Equatable, Sendable {
        case item
        case serverWindow
        case none
    }

    public enum PreviousResult: Equatable, Sendable {
        case restart
        case play(QueueItem)
    }

    public enum NextResult: Equatable, Sendable {
        case play(QueueItem)
        case endOfQueue
    }

    /// ADR 0035 §The lock screen: the backward skip interval.
    public static let skipBackwardSeconds: Double = 15
    /// ADR 0035 §Previous and Next of a track item 1: the restart threshold.
    public static let restartThresholdSeconds: Double = 3
    public let source: Source
    public init(source: Source) { self.source = source }
    /// Gives the lock screen commands enabled for this source.
    public var lockCommands: Set<LockCommand> {
        switch source {
        // Pause stays for Icecast because a car or a headset can send only pause. It stops the stream.
        case .icecastStation: return [.play, .pause, .stop, .togglePlayPause]
        case .hlsStation: return [.play, .pause, .togglePlayPause, .skipBackward]
        case .track:
            return [.play, .pause, .togglePlayPause, .nextTrack, .previousTrack, .changePlaybackPosition]
        }
    }
    /// Gives the Previous and Next actions enabled for this source.
    public var previousNext: PreviousNext {
        switch source {
        case .icecastStation: return .none
        case .hlsStation: return .backOnly
        case .track: return .queueTracks
        }
    }
    /// Gives the seek range enabled for this source.
    public var seekRange: SeekRange {
        switch source {
        case .icecastStation: return .none
        case .hlsStation: return .serverWindow
        case .track: return .item
        }
    }
    /// Gives true when this source uses an HLS window.
    public var hasWindow: Bool { source == .hlsStation }
    /// Gives the main control for the current playback state.
    public func mainControl(for state: PlaybackState) -> MainControl {
        switch source {
        case .icecastStation: return state.canStop ? .stop : .play
        case .hlsStation:
            switch state {
            case .connecting, .playing: return .pause
            case .stopped, .paused, .interrupted, .failed: return .play
            }
        case .track:
            switch state {
            case .connecting, .playing: return .pause
            case .stopped, .paused, .interrupted, .failed: return .play
            }
        }
    }

    /// ADR 0035 §Previous and Next of a track items 1, 2 and 4.
    public static func previous(in queue: inout PlaybackQueue, positionSeconds: Double) -> PreviousResult {
        guard positionSeconds <= restartThresholdSeconds else { return .restart }
        guard let item = queue.previousFromHistory() else { return .restart }
        return .play(item)
    }

    /// ADR 0035 §Previous and Next of a track item 3; ADR 0034 §The end of the queue item 1.
    public static func next(in queue: inout PlaybackQueue) -> NextResult {
        guard let item = queue.advance() else { return .endOfQueue }
        return .play(item)
    }
}
