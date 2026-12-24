import MusicIndexFFI

extension MainControl {
    /// The symbol of the main control in the player and the tray (musicindex ADR 0154 R-GLYPH-1 item 8).
    public var symbol: String {
        switch self {
        case .play: "play.circle.fill"
        case .pause: "pause.circle.fill"
        case .stop: "stop.circle.fill"
        }
    }

    /// The symbol of the main control on the full screen video, which has its own dark circle behind it.
    public var plainSymbol: String {
        switch self {
        case .play: "play.fill"
        case .pause: "pause.fill"
        case .stop: "stop.fill"
        }
    }
}
