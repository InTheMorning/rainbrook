#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The Boosts screen of ADR 0048 items 26 to 28.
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
                    LabeledContent("Auto-boost", value: autoBoostOn ? "On" : "Off")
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

/// ADR 0048 items 17 and 18: each field stores the value of a valid edit at once.
private struct EachBoostSettingsSection: View {
    @State private var amount = String(BoostSettings().amountSats)
    @State private var message = BoostSettings().message
    @State private var senderName = BoostSettings().senderName
    @State private var appName = BoostSettings().storedAppName
    @State private var amountError: String?
    @State private var messageError: String?
    @State private var senderError: String?
    @State private var appError: String?
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Section("Each boost") {
            HStack {
                TextField("Boost amount", text: $amount)
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("boostAmountField")
                Text("sats").foregroundStyle(.secondary)
            }
            if let amountError { Text(amountError).foregroundStyle(Color.danger) }
            // A vertical text field gave VoiceOver no label, and it stayed active in the disabled section (ADR 0048
            // item 26). Accessibility audit of 2026-12-16 on x86sim.
            TextField("Boost message", text: $message, axis: .vertical)
                .accessibilityLabel("Boost message")
                .disabled(!isEnabled)
                .allowsHitTesting(isEnabled)
                .accessibilityIdentifier("boostMessageField")
            if let messageError { Text(messageError).foregroundStyle(Color.danger) }
            TextField("From", text: $senderName, prompt: Text("Your name"))
                .accessibilityIdentifier("boostSenderField")
            if let senderError { Text(senderError).foregroundStyle(Color.danger) }
            TextField("App name", text: $appName, prompt: Text("Rainbrook"))
                .accessibilityIdentifier("boostAppNameField")
            if let appError { Text(appError).foregroundStyle(Color.danger) }
        }
        .keyboardDismissal(.part)
        .onChange(of: amount) { _, text in
            switch boostEditAmount(text: text, stored: Int64(BoostSettings().amountSats)) {
            case .valid(let value):
                BoostSettings().amountSats = Int(value)
                amountError = nil
            case .invalid(let error): amountError = error
            }
        }
        .onChange(of: message) { _, text in
            switch boostEditMessage(text: text) {
            case .valid(let value):
                BoostSettings().message = value
                messageError = nil
            case .invalid(let error): messageError = error
            }
        }
        .onChange(of: senderName) { _, text in
            switch boostEditSenderName(text: text) {
            case .valid(let value):
                BoostSettings().senderName = value
                senderError = nil
            case .invalid(let error): senderError = error
            }
        }
        .onChange(of: appName) { _, text in
            switch boostEditAppName(text: text) {
            case .valid(let value):
                BoostSettings().appName = value
                appError = nil
            case .invalid(let error): appError = error
            }
        }
    }
}
#endif
