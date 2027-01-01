import Foundation
import MusicIndexFFI

/// The screen text and VoiceOver text of a row line (musicindex ADR 0180 R-ROWTEXT-1).
public struct RowLineText: Equatable, Sendable {
    public struct Part: Equatable, Sendable {
        public enum Style: Equatable, Sendable {
            case plain, fallbackCredit, date, duration, liveNow, timeLeft, played
            case startTime(Int64)
        }

        public let visible: String?
        public let spoken: String?
        public let style: Style
        public var usesAccent: Bool { style == .timeLeft || style == .played }
        public var symbol: String? { style == .played ? "checkmark" : nil }

        fileprivate init(_ text: String?, spoken: String? = nil, style: Style = .plain) {
            visible = text
            self.spoken = spoken ?? text
            self.style = style
        }
    }

    public static let separator = " · "
    public static let spokenSeparator = ", "

    public let dot: RowLineDot?
    public let parts: [Part]

    public var visible: String { parts.compactMap(\.visible).joined(separator: Self.separator) }
    public var spoken: String { parts.compactMap(\.spoken).joined(separator: Self.spokenSeparator) }

    public func lineLimit(isAccessibilitySize: Bool, isTile: Bool) -> Int? {
        let wraps = parts.contains { $0.style == .date || $0.style == .duration || $0.usesAccent }
        return isAccessibilitySize || wraps ? nil : (isTile ? 2 : 1)
    }

    public init(_ line: RowLine, locale: Locale = appLocale, timeZone: TimeZone = .current,
                language: String = appLanguage) {
        dot = line.dot
        parts = line.parts.map { part in
            switch part {
            case .type(let word), .state(let word):
                Part(word)
            case .feedName(let text), .itemTitle(let text), .count(_, _, let text):
                Part(text)
            case .timeLeft(let text):
                Part(text, style: .timeLeft)
            case .played(let word):
                Part(word, style: .played)
            case .credit(let text, let fallback):
                Part(text, style: fallback ? .fallbackCredit : .plain)
            case .date(let seconds, let part):
                Part(PageHeaderText.date(unixSecs: seconds, part: part == .year ? .year : nil,
                                         locale: locale, timeZone: timeZone), style: .date)
            case .dateRange(let oldest, let newest):
                Part(PageHeaderText.singlesSpan(oldest: oldest, newest: newest, locale: locale,
                                                timeZone: timeZone, language: language), style: .date)
            case .duration(let seconds):
                Part(playTimeText(seconds: Double(seconds)),
                     spoken: playTimeSpoken(seconds: Double(seconds), language: language), style: .duration)
            case .liveNow(let word):
                Part(word, style: .liveNow)
            case .startTime(let seconds):
                Part(nil, style: .startTime(seconds))
            }
        }
    }

    public static func plain(_ text: String) -> [RowLine] {
        text.isEmpty ? [] : [RowLine(dot: nil, parts: [.itemTitle(text: text)])]
    }
}
