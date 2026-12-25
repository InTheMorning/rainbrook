import Foundation
import MusicIndexFFI

/// musicindex ADR 0166: the date text and the navigation title of a page.
public enum PageHeaderText {
    /// Formats the date in the language and the time zone of the reader.
    public static func date(unixSecs: Int64, part: PageDatePart?, locale: Locale = appLocale,
                            timeZone: TimeZone = .current) -> String {
        dateText(unixSecs: unixSecs, template: dateTemplate(part), locale: locale, timeZone: timeZone)
    }

    private static func dateText(unixSecs: Int64, template: String, locale: Locale, timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(unixSecs)))
    }

    private static func dateTemplate(_ part: PageDatePart?) -> String {
        switch part {
        case .year: "y"
        case .monthYear: "MMMy"
        case nil: "yMMMd"
        }
    }

    public static func spanDay(unixSecs: Int64, locale: Locale = appLocale, timeZone: TimeZone = .current) -> SpanDay {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let date = Date(timeIntervalSince1970: TimeInterval(unixSecs))
        return SpanDay(year: Int32(calendar.component(.year, from: date)),
                       month: UInt32(calendar.component(.month, from: date)),
                       day: UInt32(calendar.component(.day, from: date)),
                       monthDayText: dateText(unixSecs: unixSecs, template: "MMMd", locale: locale, timeZone: timeZone),
                       dateText: dateText(unixSecs: unixSecs, template: "yMMMd", locale: locale, timeZone: timeZone))
    }

    public static func singlesSpan(oldest: Int64, newest: Int64, locale: Locale = appLocale,
                                   timeZone: TimeZone = .current, language: String = appLanguage) -> String {
        singlesSpanText(oldest: spanDay(unixSecs: oldest, locale: locale, timeZone: timeZone),
                        newest: spanDay(unixSecs: newest, locale: locale, timeZone: timeZone), language: language)
    }

    /// The crate gives the words around the date of the metadata line.
    public static func metadata(_ line: PageMetadataLine, locale: Locale = appLocale,
                                timeZone: TimeZone = .current) -> String {
        let text = line.date.map { date(unixSecs: $0.unixSecs, part: $0.part, locale: locale, timeZone: timeZone) }
        return pageMetadataText(line: line, dateText: text, language: appLanguage)
    }

    /// The bar shows the title only after the header title goes out of view.
    public static func barTitle(pageTitle: String, headerTitleVisible: Bool) -> String? {
        headerTitleVisible ? nil : pageTitle
    }
}
