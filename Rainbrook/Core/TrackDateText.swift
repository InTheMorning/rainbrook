import Foundation
import MusicIndexFFI

/// ADR 0031 rules 6 to 8: the date text of the lines. The crate `musicindex-stream` gives the publication day of the
/// lines. The text stays in the app, because it uses the locale.
extension TrackLines {
    /// The accessibility label of the date line (ADR 0031 rule 8, musicindex glossary row "Publication date").
    public static let dateAccessibilityName = "Publication date"

    /// ADR 0031 rules 6 and 7: the text of the date line, or nil when the track has no date.
    public func dateText(locale: Locale = .current) -> String? {
        date?.shownText(locale: locale)
    }

    /// ADR 0031 rule 8: the accessibility label of the date line, or nil when the track has no date.
    public func dateAccessibilityLabel(locale: Locale = .current) -> String? {
        dateText(locale: locale).map { "\(Self.dateAccessibilityName), \($0)" }
    }
}

extension RelayPublicationDay {
    /// ADR 0031 rule 7: the medium date style of `locale`, in the Gregorian calendar in UTC.
    /// The shown day is thus the same in each time zone, for example "Nov 12, 2026".
    public func shownText(locale: Locale = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        let utc = TimeZone(identifier: "UTC")!
        calendar.timeZone = utc
        let components = DateComponents(year: Int(year), month: Int(month), day: Int(day))
        let date = calendar.date(from: components)!
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = utc
        formatter.locale = locale
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}
