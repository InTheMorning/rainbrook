import Foundation
import MusicIndexFFI

/// musicindex ADR 0142: the date text and the navigation title of a page.
public enum PageHeaderText {
    /// Formats the date in the language and the time zone of the reader.
    public static func date(unixSecs: Int64, part: PageDatePart?, locale: Locale = appLocale,
                            timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        let template: String
        switch part {
        case .year: template = "y"
        case .monthYear: template = "MMMy"
        case nil: template = "yMMMd"
        }
        formatter.setLocalizedDateFormatFromTemplate(template)
        return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(unixSecs)))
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
