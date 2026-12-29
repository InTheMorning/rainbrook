import Foundation

/// musicindex ADR 0162: the text that the app owns.
///
/// `Rainbrook/Localizable.xcstrings` has the text of each language. The key is the English text.
/// `scripts/check-strings.py` examines each key.
///
/// `context` separates two English texts that are equal and have different meanings. The key is then `Show#podcast`,
/// and the English text is `Show`.
///
/// Each value has the place `%@`, `%1$@` or `%2$@` in the key.
public func appText(_ key: String, context: String? = nil, _ values: String...) -> String {
    let format = Bundle.main.localizedString(forKey: context.map { "\(key)#\($0)" } ?? key, value: key, table: nil)
    // A text with no value can have a percent sign, so it is not a format.
    guard !values.isEmpty else { return format }
    return String(format: format, locale: appLocale, arguments: values.map { $0 as NSString as CVarArg })
}

/// A text with a count. The key has the place `%lld` for the count, and the catalog has its plural forms.
/// The values come after the count, with the places `%2$@` and `%3$@`.
public func appText(_ key: String, count: Int, _ values: String...) -> String {
    let format = Bundle.main.localizedString(forKey: key, value: key, table: nil)
    return String(format: format, locale: appLocale, arguments: [Int64(count)] + values.map { $0 as NSString as CVarArg })
}

/// The unit after a number field, for example "sat" or "sats". The field shows the number.
/// The catalog has the number, the mark `|` and the word, because a plural form must have its number.
public func unitWord(_ text: String) -> String {
    text.firstIndex(of: "|").map { String(text[text.index(after: $0)...]) } ?? text
}

/// The lines of a menu item. A line break in the text of the catalog starts the second, smaller line, so each language
/// selects if a name has its own line (ADR 0034 §Add more from the album or the artist item 8).
public func menuLines(_ text: String) -> (title: String, detail: String?) {
    let lines = text.split(separator: "\n", maxSplits: 1).map(String.init)
    return (lines.first ?? text, lines.count > 1 ? lines[1] : nil)
}

/// The language of the labels (ADR 0162 R-LANG-5 item 5). It is not always the language of the system.
public var appLanguage: String { Bundle.main.preferredLocalizations.first ?? "en" }

/// The locale for each date and each number. The region formats of the system stay when the system has the language
/// of the labels.
public var appLocale: Locale { textLocale(language: appLanguage, system: .current) }

func textLocale(language: String, system: Locale) -> Locale {
    let tag = Locale(identifier: language)
    return tag.language.languageCode == system.language.languageCode ? system : tag
}
