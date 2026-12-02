import Foundation

/// musicindex ADR 0085 R-DATE-1: formats a duration.
public enum PlayTimeText {
    /// Rounds down to whole seconds. A negative or non-finite value gives "0:00".
    public static func text(seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(min(floor(seconds), 9_000_000_000_000_000_000))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remainder = total % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, remainder) }
        return String(format: "%d:%02d", total / 60, remainder)
    }

    /// Gives the duration followed by "behind live".
    public static func behindLive(seconds: Double) -> String { text(seconds: seconds) + " behind live" }

    /// Gives a VoiceOver duration and omits each zero part, except when the duration is zero.
    public static func spoken(seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0 seconds" }
        let total = Int(min(floor(seconds), 9_000_000_000_000_000_000))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let remainder = total % 60
        var parts: [String] = []
        if hours > 0 { parts.append("\(hours) \(hours == 1 ? "hour" : "hours")") }
        if minutes > 0 { parts.append("\(minutes) \(minutes == 1 ? "minute" : "minutes")") }
        if remainder > 0 || parts.isEmpty { parts.append("\(remainder) \(remainder == 1 ? "second" : "seconds")") }
        return parts.joined(separator: " ")
    }
}
