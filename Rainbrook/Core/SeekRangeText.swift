import Foundation
import MusicIndexFFI

/// The playback log text of the seek range of an HLS live item (hls-seek-window-brief part 1 of 2026-12-07).
/// It shows if the app subtracts the margin of ADR 0035 §The HLS window item 3 a second time.
public enum SeekRangeText {
    /// "seek range 100.0 to 112.0 s (12.0 s)", or "seek range none".
    public static func range(start: Double?, end: Double?) -> String {
        guard let start, let end, start.isFinite, end.isFinite else { return "seek range none" }
        return String(format: "seek range %.1f to %.1f s (%.1f s)", start, end, end - start)
    }

    /// True when the player screen shows the seek bar for this window (PlayerView).
    public static func showsBar(_ window: HlsWindow?) -> Bool {
        guard let window else { return false }
        return window.latestPosition() > window.start()
    }

    /// The log line of a change of the seek bar.
    public static func barLine(window: HlsWindow?, start: Double?, end: Double?, targetDuration: Double?) -> String {
        let shown = showsBar(window) ? "shown" : "none"
        let target = targetDuration.map { String(format: "%.1f s", $0) } ?? "unknown"
        let latest = window.map { String(format: "%.1f s", $0.latestPosition()) } ?? "none"
        return "Seek bar \(shown): \(range(start: start, end: end)), target duration \(target), latest position \(latest)" // Log text
    }
}
