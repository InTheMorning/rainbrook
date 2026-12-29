import Foundation

/// The setting **Seek bar**: the look of the seek bar of a track on the player screen (ADR 0035 §The seek of an
/// on-demand item item 6). Rainbrook for Android uses the same key and values.
public enum SeekBarLook: String, CaseIterable, Sendable {
    case colors, plain

    public static let key = "rainbrook.player.seekBar"

    public var title: String {
        switch self {
        case .colors: appText("Colors")
        case .plain: appText("Plain")
        }
    }
}
