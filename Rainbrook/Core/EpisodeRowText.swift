import Foundation
import MusicIndexFFI

/// musicindex ADR 0175: the date text of a podcast episode row.
public enum EpisodeRowText {
    /// The publish date of an episode. A music track and an episode with no date give nil.
    public static func date(group: MediumGroup, pubDate: Int64?, locale: Locale = appLocale,
                            timeZone: TimeZone = .current) -> String? {
        guard group == .podcast, let pubDate else { return nil }
        return PageHeaderText.date(unixSecs: pubDate, part: nil, locale: locale, timeZone: timeZone)
    }

    /// One item of the second line of a row in a list with many releases or shows.
    public enum Item: Equatable, Sendable {
        case typeWord(String)
        case date(String)
        case credit(String)

        public var text: String {
            switch self { case .typeWord(let text), .date(let text), .credit(let text): text }
        }
    }

    /// The items in their sequence: the date comes after the type word and before the credit. The list has no
    /// empty item, so there is no separator for it.
    public static func items(typeWord: String?, date: String?, credit: String) -> [Item] {
        [typeWord.map(Item.typeWord), date.map(Item.date), .credit(credit)].compactMap { $0 }.filter { !$0.text.isEmpty }
    }
}
