import Foundation

/// ADR 0039 item 4: the daily limit is an amount in sats, or no limit.
public enum DailyLimit: Hashable, Sendable {
    case sats(Int)
    case noLimit

    /// ADR 0039 item 2.
    public static let customRange = 1...1_000_000
}

/// A daily sats limit, the quantity spent, and the day it applies to.
public struct SpendingLimit: Equatable, Sendable {
    /// ADR 0039 item 1: the daily limit when UserDefaults holds no value.
    public static let defaultDailyLimit = DailyLimit.noLimit
    /// ADR 0039 item 5: the first amount of Custom, and the amount for a stored amount out of the range.
    public static let fallbackDailySats = 1000
    /// The daily limit choices a user can pick, in sats.
    public static let choices = [100, 500, 1000, 2500, 5000, 10000]

    public let daily: DailyLimit
    public let spentSats: Int
    /// The day that the spent quantity applies to, as "yyyy-MM-dd", in the local time zone.
    public let day: String

    public init(daily: DailyLimit, spentSats: Int, day: String) {
        self.daily = daily
        self.spentSats = spentSats
        self.day = day
    }

    /// The sats left to spend on the given day.
    /// The spent quantity is 0 when the given day differs from the stored day.
    public func remaining(on day: String) -> Int? {
        guard case .sats(let dailySats) = daily else { return nil }
        let spent = day == self.day ? spentSats : 0
        return max(0, dailySats - spent)
    }

    /// ADR 0039 item 3: no limit permits each positive amount.
    public func permits(_ amount: Int, on day: String) -> Bool {
        guard amount > 0 else { return false }
        guard let remainingSats = remaining(on: day) else { return true }
        return amount <= remainingSats
    }

    /// A copy with the quantity added to the spent sats for the given day.
    /// On a new day, the spent quantity starts from the quantity.
    public func recording(_ amount: Int, on day: String) -> SpendingLimit {
        let spent = day == self.day ? spentSats + amount : amount
        return SpendingLimit(daily: daily, spentSats: spent, day: day)
    }

    /// The day key for the given date, as "yyyy-MM-dd", in the calendar time zone.
    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 0
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        return String(format: "%04d-%02d-%02d", year, month, day)
    }
}

/// Stores the daily spending limit and the spent sats, in UserDefaults.
public struct SpendingLimitStore {
    private let defaults: UserDefaults
    private let dailySatsKey = "rainbrook.dailyLimitSats"
    private let dailyLimitOffKey = "rainbrook.dailyLimitOff"
    private let spentSatsKey = "rainbrook.spentSats"
    private let spentDayKey = "rainbrook.spentDay"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The last valid amount, even when the daily limit is off.
    public var storedDailySats: Int {
        guard let stored = defaults.object(forKey: dailySatsKey) as? Int,
              DailyLimit.customRange.contains(stored) else {
            return SpendingLimit.fallbackDailySats
        }
        return stored
    }

    /// The current spending limit, as read from UserDefaults.
    public var limit: SpendingLimit {
        let daily: DailyLimit
        if defaults.bool(forKey: dailyLimitOffKey) {
            daily = .noLimit
        } else if defaults.object(forKey: dailySatsKey) != nil {
            // ADR 0039 item 5: an installed app keeps the amount that the listener saved.
            daily = .sats(storedDailySats)
        } else {
            daily = SpendingLimit.defaultDailyLimit
        }
        let spentSats = defaults.object(forKey: spentSatsKey) as? Int ?? 0
        let day = defaults.string(forKey: spentDayKey) ?? SpendingLimit.dayKey(for: Date())
        return SpendingLimit(daily: daily, spentSats: spentSats, day: day)
    }

    /// ADR 0039 item 5: the amount key stays set when the limit is off.
    public func setDailyLimit(_ limit: DailyLimit) {
        switch limit {
        case .sats(let sats):
            defaults.set(sats, forKey: dailySatsKey)
            defaults.set(false, forKey: dailyLimitOffKey)
        case .noLimit:
            defaults.set(true, forKey: dailyLimitOffKey)
        }
    }

    /// Records a spend of the quantity on the given day, and stores the result.
    public func record(_ amount: Int, on day: String) {
        let updated = limit.recording(amount, on: day)
        defaults.set(updated.spentSats, forKey: spentSatsKey)
        defaults.set(updated.day, forKey: spentDayKey)
    }
}
