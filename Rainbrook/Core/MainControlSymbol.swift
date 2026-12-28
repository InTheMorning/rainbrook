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

    /// The symbol of the main control on a circle of the view: the full screen video and the live row of a page.
    public var plainSymbol: String {
        switch self {
        case .play: "play.fill"
        case .pause: "pause.fill"
        case .stop: "stop.fill"
        }
    }

    /// The spoken name of the main control.
    public var spokenName: String {
        switch self {
        case .play: appText("Play")
        case .pause: appText("Pause")
        case .stop: appText("Stop")
        }
    }
}
