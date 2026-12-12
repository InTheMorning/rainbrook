import Foundation
import MusicIndexFFI

/// ADR 0048 item 18: the result of a text or number field edit.
public enum FieldEdit<Value: Equatable & Sendable>: Equatable, Sendable {
    case valid(Value)
    case invalid(String)
}

public enum SettingsEdit {
    public static func boostAmount(_ text: String, stored: Int) -> FieldEdit<Int> {
        guard let value = BoostSettings.parseAmount(text) else {
            return .invalid("Enter 1 to 100,000 sats. The amount stays \(grouped(stored)) sats.")
        }
        return .valid(value)
    }

    public static func minimumPlaySeconds(_ text: String, stored: Int) -> FieldEdit<Int> {
        guard let value = BoostSettings.parseMinimumPlaySeconds(text) else {
            return .invalid("Enter 0 to 600 seconds. The time stays \(grouped(stored)) seconds.")
        }
        return .valid(value)
    }

    public static func customDailyLimit(_ text: String, stored: Int) -> FieldEdit<Int> {
        guard let value = Int(text.trimmingCharacters(in: .whitespacesAndNewlines)),
              (Int(dailyLimitConstants().minimum)...Int(dailyLimitConstants().maximum)).contains(value) else {
            return .invalid("Enter 1 to 1,000,000 sats. The limit stays \(grouped(stored)) sats.")
        }
        return .valid(value)
    }

    public static func boostMessage(_ text: String) -> FieldEdit<String> {
        text.count <= BoostSettings.maxMessageLength ? .valid(text) : .invalid("Use a maximum of 200 characters.")
    }

    public static func senderName(_ text: String) -> FieldEdit<String> {
        text.count <= BoostSettings.maxNameLength ? .valid(text) : .invalid("Use a maximum of 64 characters.")
    }

    public static func appName(_ text: String) -> FieldEdit<String> {
        senderName(text)
    }

    private static func grouped(_ value: Int) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US")))
    }
}
