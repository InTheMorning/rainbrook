#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The Boosts screen of ADR 0058 items 26 to 28.
struct BoostsSettingsView: View {
    @ObservedObject var wallet: WalletSettingsModel
    let boostStatus: String?
    static let historyTitle: LocalizedStringKey = "Boost history"
    @State private var autoBoostOn = BoostSettings().isEnabled

    private var walletConnected: Bool {
        if case .connected = wallet.state { return true }
        return false
    }

    var body: some View {
        Form {
            if !walletConnected {
                Section {
                    Text("Boosts need a wallet.")
                    NavigationLink("Connect a Wallet", value: SettingsRoute.root(.wallet))
                }
            }
            Section {
                NavigationLink(value: SettingsRoute.autoBoost) {
                    LabeledContent("Auto-boost", value: autoBoostOn ? appText("On") : appText("Off"))
                }
            }
            .disabled(!walletConnected)
            EachBoostSettingsSection()
                .disabled(!walletConnected)
            if let boostStatus {
                Section("Last boost") {
                    Text(boostStatus)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("boostStatus")
                }
                .disabled(!walletConnected)
            }
            Section {
                NavigationLink(value: SettingsRoute.boostHistory) {
                    Text(Self.historyTitle).frame(minHeight: 44)
                }
                    .accessibilityIdentifier("boostHistoryLink")
            }
            .disabled(!walletConnected)
        }
        .keyboardDismissal(.screen)
        .onAppear { autoBoostOn = BoostSettings().isEnabled }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            autoBoostOn = BoostSettings().isEnabled
        }
        .navigationTitle("Boosts")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// The boost history page of the Boosts screen.
struct BoostHistorySettingsView: View {
    var body: some View {
        List { BoostHistoryList() }
            .navigationTitle(BoostsSettingsView.historyTitle)
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// ADR 0058 items 17 and 18: each field stores the value of a valid edit at once.
private struct EachBoostSettingsSection: View {
    @State private var amount = String(BoostSettings().amountSats)
    @State private var message = BoostSettings().message
    @State private var senderName = BoostSettings().senderName
    @State private var amountError: String?
    @State private var messageError: String?
    @State private var senderError: String?
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Section {
            HStack {
                TextField(EachBoostField.amount.title, text: $amount)
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("boostAmountField")
                Text(unitWord(appText("%lld|sats", count: Int(amount) ?? 0))).foregroundStyle(.secondary)
            }
            if let amountError { Text(amountError).foregroundStyle(Color.danger) }
            // A vertical text field gave VoiceOver no label, and it stayed active in the disabled section (ADR 0058
            // item 26). Accessibility audit of 2026-12-16 on x86sim.
            TextField(EachBoostField.message.title, text: $message, axis: .vertical)
                .accessibilityLabel(EachBoostField.message.title)
                .disabled(!isEnabled)
                .allowsHitTesting(isEnabled)
                .accessibilityIdentifier("boostMessageField")
            if let messageError { Text(messageError).foregroundStyle(Color.danger) }
            TextField(EachBoostField.from.title, text: $senderName)
                .accessibilityIdentifier("boostSenderField")
            if let senderError { Text(senderError).foregroundStyle(Color.danger) }
        } header: {
            Text("Each boost")
        } footer: {
            // musicindex ADR 0145 R-ABOUT-5 item 2 (item P4).
            Text(BoostTextNotice.eachBoostFooter).accessibilityIdentifier("eachBoostFooter")
        }
        .keyboardDismissal(.part)
        .onChange(of: amount) { _, text in
            switch boostEditAmount(text: text, stored: Int64(BoostSettings().amountSats), language: appLanguage) {
            case .valid(let value):
                BoostSettings().amountSats = Int(value)
                amountError = nil
            case .invalid(let error): amountError = error
            }
        }
        .onChange(of: message) { _, text in
            switch boostEditMessage(text: text, language: appLanguage) {
            case .valid(let value):
                BoostSettings().message = value
                messageError = nil
            case .invalid(let error): messageError = error
            }
        }
        .onChange(of: senderName) { _, text in
            switch boostEditSenderName(text: text, language: appLanguage) {
            case .valid(let value):
                BoostSettings().senderName = value
                senderError = nil
            case .invalid(let error): senderError = error
            }
        }
    }
}
#endif
