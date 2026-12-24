#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct BoostOverrideSheet: View {
    struct Target: Identifiable, Sendable {
        let target: BoostOverrideTarget
        let name: String
        var id: BoostOverrideTarget { target }
    }

    let targets: [Target]
    @Environment(\.dismiss) private var dismiss
    @State private var selected: BoostOverrideTarget?
    @State private var choice = Choice.useDefault
    @State private var amountText = ""
    @State private var saveFailed = false

    private enum Choice: Hashable {
        case useDefault, amount, never
    }

    private var current: Target? {
        targets.first { $0.target == selected } ?? targets.first
    }

    /// The lib edit result of the amount text. The stored amount is the saved override amount, else the default.
    private var amountEdit: BoostNumberEdit {
        var stored = Int64(BoostSettings().amountSats)
        if let current, case .amount(let sats) = BoostOverrides().choice(for: current.target) { stored = sats }
        return boostEditAmount(text: amountText, stored: stored, language: appLanguage)
    }

    private var amount: Int64? {
        if case .valid(let value) = amountEdit { value } else { nil }
    }

    var body: some View {
        NavigationStack {
            Form {
                if targets.count > 1 {
                    Picker("Auto-boost", selection: $selected) {
                        ForEach(targets) { target in
                            Text(target.name).tag(Optional(target.target))
                        }
                    }
                    .frame(minHeight: 44)
                } else if let current {
                    Text(current.name).frame(minHeight: 44)
                }
                Section {
                    choiceRow(appText("Use the default"), value: .useDefault)
                    choiceRow(appText("A different amount"), value: .amount)
                    if choice == .amount {
                        HStack {
                            TextField("Boost amount", text: $amountText)
                                .keyboardType(.numberPad)
                            Text(unitWord(appText("%lld|sats", count: Int(amountText) ?? 0))).foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 44)
                        if case .invalid(let error) = amountEdit {
                            Text(error)
                        }
                    }
                    choiceRow(appText("Never auto-boost"), value: .never)
                }
                if saveFailed { Text("The override was not saved. Tap Save to try again.") }
                Button { save() } label: {
                    Text("Save")
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                    .buttonStyle(.borderedProminent)
                    .disabled(current == nil || (choice == .amount && amount == nil))
            }
            .keyboardDismissal(.screen)
            .navigationTitle("Auto-boost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.frame(minWidth: 44, minHeight: 44)
                }
            }
            .onAppear {
                selected = targets.first?.target
                loadChoice()
            }
            .onChange(of: selected) { _, _ in loadChoice() }
        }
    }

    private func choiceRow(_ title: String, value: Choice) -> some View {
        Button { choice = value } label: {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if choice == value { Image(systemName: "checkmark").accessibilityHidden(true) }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(choice == value ? .isSelected : [])
    }

    private func loadChoice() {
        saveFailed = false
        guard let current else { return }
        switch BoostOverrides().choice(for: current.target) {
        case nil: choice = .useDefault
        case .never: choice = .never
        case .amount(let amount):
            choice = .amount
            amountText = String(amount)
        }
    }

    private func save() {
        guard let current else { return }
        let value: BoostOverrideChoice?
        switch choice {
        case .useDefault: value = nil
        case .never: value = .never
        case .amount:
            guard let amount else { return }
            value = .amount(sats: amount)
        }
        guard BoostOverrides().set(value, for: current.target, name: current.name) else {
            saveFailed = true
            return
        }
        dismiss()
    }
}
#endif
