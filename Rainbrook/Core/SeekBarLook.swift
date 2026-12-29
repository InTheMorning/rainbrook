import Foundation

/// The setting **Seek bar**: the look of the seek bar of a track on the player screen (ADR 0035 §The seek of an
/// on-demand item item 6). Rainbrook for Android uses the same key and values.
public enum SeekBarLook: String, CaseIterable, Sendable {
    case colors, plain

    public static let key = "rainbrook.player.seekBar"
    /// The value of a person who did not change the setting (musicindex ADR 0176 R-MOODBAR-4).
    public static let initial = SeekBarLook.plain

    /// The source of the color calculation. **Plain** calculates no colors (musicindex ADR 0176 R-MOODBAR-4 item 3).
    public func colorSource<Source>(_ source: Source?) -> Source? { self == .colors ? source : nil }

    public var title: String {
        switch self {
        case .colors: appText("Colors")
        case .plain: appText("Plain")
        }
    }
}
