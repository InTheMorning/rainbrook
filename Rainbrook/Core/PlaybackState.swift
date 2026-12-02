public enum PlaybackState: Equatable, Sendable {
    case stopped
    case connecting
    case playing
    /// ADR 0035 §Pause and Stop: an HLS stream keeps its item and its position.
    case paused
    case interrupted
    case failed(String)

    /// The status text of the player screen, or nil when the screen shows no status for the state.
    /// ADR 0014 §Player screen: the Play button, the pulse and the Stop button show the other states.
    public var statusText: String? {
        switch self {
        case .stopped, .connecting, .playing, .paused: return nil
        case .interrupted: return "Playback interrupted"
        case .failed: return "Cannot play the stream"
        }
    }

    public var canStop: Bool {
        switch self {
        case .connecting, .playing, .paused, .interrupted: return true
        case .stopped, .failed: return false
        }
    }

    public var errorMessage: String? {
        if case let .failed(message) = self { return message }
        return nil
    }
}
