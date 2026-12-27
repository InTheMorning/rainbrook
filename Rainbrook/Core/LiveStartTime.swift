import Foundation
import MusicIndexFFI

public func liveStartTime(start: Int64, now: Date, locale: Locale = appLocale,
                          timeZone: TimeZone = .current) -> StartTime {
    let startDate = Date(timeIntervalSince1970: TimeInterval(start))
    return StartTime(
        startUnix: start, nowUnix: Int64(now.timeIntervalSince1970.rounded(.down)),
        startOffsetSeconds: Int32(timeZone.secondsFromGMT(for: startDate)),
        nowOffsetSeconds: Int32(timeZone.secondsFromGMT(for: now)),
        clock: dateText(unixSecs: start, template: "jmm", locale: locale, timeZone: timeZone),
        date: dateText(unixSecs: start, template: "EEEdMMM", locale: locale, timeZone: timeZone)
    )
}
