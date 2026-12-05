#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// ADR 0039 items 1, 2 and 6: the daily limit choices of the Wallet section and of the Auto-boost screen.
struct DailyLimitPicker: View {
    private enum Choice: Hashable {
        case sats(Int)
        case custom
        case noLimit
    }

    @Binding var dailyLimit: DailyLimit
    let pickerIdentifier: String
    @State private var customAmount: Int
    /// The listener selected Custom. A custom amount can be equal to an amount of the list.
    @State private var customSelected: Bool

    init(dailyLimit: Binding<DailyLimit>, pickerIdentifier: String) {
        _dailyLimit = dailyLimit
        self.pickerIdentifier = pickerIdentifier
        if case .sats(let sats) = dailyLimit.wrappedValue {
            _customAmount = State(initialValue: sats)
            _customSelected = State(initialValue: !SpendingLimit.choices.contains(sats))
        } else {
            _customAmount = State(initialValue: SpendingLimitStore().storedDailySats)
            _customSelected = State(initialValue: false)
        }
    }

    private var selection: Binding<Choice> {
        Binding(
            get: {
                guard case .sats(let sats) = dailyLimit else { return .noLimit }
                return customSelected || !SpendingLimit.choices.contains(sats) ? .custom : .sats(sats)
            },
            set: { choice in
                switch choice {
                case .sats(let sats):
                    customSelected = false
                    dailyLimit = .sats(sats)
                    customAmount = sats
                case .custom:
                    // ADR 0039 item 2: the field starts with the last amount.
                    customSelected = true
                    if case .sats(let sats) = dailyLimit {
                        customAmount = sats
                    } else {
                        dailyLimit = .sats(customAmount)
                    }
                case .noLimit:
                    customSelected = false
                    dailyLimit = .noLimit
                }
            }
        )
    }

    private var customAmountBinding: Binding<Int> {
        Binding(
            get: { customAmount },
            set: { value in
                customAmount = value
                if DailyLimit.customRange.contains(value) {
                    dailyLimit = .sats(value)
                }
            }
        )
    }

    var body: some View {
        Picker("Daily limit", selection: selection) {
            ForEach(SpendingLimit.choices, id: \.self) { sats in
                Text("\(sats) sats").tag(Choice.sats(sats))
            }
            Text("Custom").tag(Choice.custom)
            Text("No limit").tag(Choice.noLimit)
        }
        .keyboardDismissal(.part)
        .accessibilityIdentifier(pickerIdentifier)
        if selection.wrappedValue == .custom {
            TextField("Sats each day", value: customAmountBinding, format: .number)
                .keyboardType(.numberPad)
                .accessibilityIdentifier("\(pickerIdentifier)CustomField")
        }
    }
}
#endif
