import Foundation

/// ADR 0035: controls and lock screen commands for each station source.
public struct TransportModel: Equatable, Sendable {
    public enum Source: Equatable, Sendable { case icecastStation, hlsStation }
    public enum MainControl: Equatable, Sendable { case play, pause, stop }
    public enum LockCommand: Hashable, Sendable, CaseIterable {
        case play, pause, stop, togglePlayPause, skipBackward, skipForward
        case nextTrack, previousTrack, changePlaybackPosition
    }
    /// ADR 0035 §The lock screen: the backward skip interval.
    public static let skipBackwardSeconds: Double = 15
    public let source: Source
    public init(source: Source) { self.source = source }
    /// Gives the lock screen commands enabled for this source.
    public var lockCommands: Set<LockCommand> {
        switch source {
        // Pause stays for Icecast because a car or a headset can send only pause. It stops the stream.
        case .icecastStation: return [.play, .pause, .stop, .togglePlayPause]
        case .hlsStation: return [.play, .pause, .togglePlayPause, .skipBackward]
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
        }
    }
}
