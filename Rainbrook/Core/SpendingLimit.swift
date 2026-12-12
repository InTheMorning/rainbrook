import Foundation
import MusicIndexFFI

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
        Int(MusicIndexFFI.storedDailySats(stored: storedAmount))
    }

    private var storedAmount: Int64? {
        guard let value = defaults.object(forKey: dailySatsKey) else { return nil }
        return (value as? Int).map(Int64.init) ?? 0
    }

    public var limit: SpendingLimit {
        spendingLimitFromStored(
            dailySats: storedAmount, limitOff: defaults.bool(forKey: dailyLimitOffKey),
            spentSats: (defaults.object(forKey: spentSatsKey) as? Int).map(Int64.init),
            spentDay: defaults.string(forKey: spentDayKey), today: SpendingLimit.dayKey(for: Date())
        )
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
        let updated = spendingLimitRecording(limit: limit, amount: Int64(amount), day: day)
        defaults.set(updated.spentSats, forKey: spentSatsKey)
        defaults.set(updated.day, forKey: spentDayKey)
    }
}

public extension SpendingLimit {
    static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return MusicIndexFFI.dayKey(year: Int32(parts.year ?? 0), month: Int32(parts.month ?? 0),
                                   day: Int32(parts.day ?? 0))
    }
}
