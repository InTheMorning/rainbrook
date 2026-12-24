#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// ADR 0058 item 29: the daily limit is on the Auto-boost screen.
struct DailyLimitPicker: View {
    private enum Choice: Hashable {
        case sats(Int64)
        case custom
        case noLimit
    }

    @Binding var dailyLimit: DailyLimit
    let pickerIdentifier: String
    @State private var customAmount: String
    @State private var editError: String?
    /// The listener selected Custom. A custom amount can be equal to an amount of the list.
    @State private var customSelected: Bool

    init(dailyLimit: Binding<DailyLimit>, pickerIdentifier: String) {
        _dailyLimit = dailyLimit
        self.pickerIdentifier = pickerIdentifier
        if case .sats(let sats) = dailyLimit.wrappedValue {
            _customAmount = State(initialValue: String(sats))
            _customSelected = State(initialValue: !dailyLimitConstants().choices.contains(sats))
        } else {
            _customAmount = State(initialValue: String(SpendingLimitStore().storedDailySats))
            _customSelected = State(initialValue: false)
        }
    }

    private var selection: Binding<Choice> {
        Binding(
            get: {
                guard case .sats(let sats) = dailyLimit else { return .noLimit }
                return customSelected || !dailyLimitConstants().choices.contains(sats) ? .custom : .sats(sats)
            },
            set: { choice in
                editError = nil
                switch choice {
                case .sats(let sats):
                    customSelected = false
                    dailyLimit = .sats(sats: sats)
                    customAmount = String(sats)
                case .custom:
                    // ADR 0039 item 2: the field starts with the last amount.
                    customSelected = true
                    if case .sats(let sats) = dailyLimit {
                        customAmount = String(sats)
                    } else {
                        dailyLimit = .sats(sats: Int64(SpendingLimitStore().storedDailySats))
                        customAmount = String(SpendingLimitStore().storedDailySats)
                    }
                case .noLimit:
                    customSelected = false
                    dailyLimit = .noLimit
                }
                SpendingLimitStore().setDailyLimit(dailyLimit)
            }
        )
    }

    var body: some View {
        Picker("Daily limit", selection: selection) {
            ForEach(dailyLimitConstants().choices, id: \.self) { sats in
                Text(boostCountText(count: Int64(sats), unit: .sat, language: appLanguage)).tag(Choice.sats(sats))
            }
            Text("Custom").tag(Choice.custom)
            Text("No limit").tag(Choice.noLimit)
        }
        .keyboardDismissal(.part)
        .accessibilityIdentifier(pickerIdentifier)
        if selection.wrappedValue == .custom {
            TextField("Sats each day", text: $customAmount)
                .keyboardType(.numberPad)
                .accessibilityIdentifier("\(pickerIdentifier)CustomField")
                .onChange(of: customAmount) { _, text in
                    switch boostEditDailyLimit(text: text, stored: Int64(SpendingLimitStore().storedDailySats), language: appLanguage) {
                    case .valid(let value):
                        dailyLimit = .sats(sats: value)
                        SpendingLimitStore().setDailyLimit(dailyLimit)
                        editError = nil
                    case .invalid(let error): editError = error
                    }
                }
            if let editError { Text(editError).foregroundStyle(Color.danger) }
        }
    }
}
#endif
