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
            ForEach(BoostsScreenSection.allCases, id: \.self) { section($0) }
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

    @ViewBuilder
    private func section(_ section: BoostsScreenSection) -> some View {
        switch section {
        case .senderName: SenderNameSettingsSection()
        case .autoBoost:
            Section {
                NavigationLink(value: SettingsRoute.autoBoost) {
                    LabeledContent(appText("Auto-boost"), mutedValue: autoBoostOn ? appText("On") : appText("Off"))
                }
            }
        case .eachBoost: EachBoostSettingsSection()
        case .lastBoost:
            if let boostStatus {
                Section(mutedTitle: appText("Last boost")) {
                    Text(boostStatus)
                        .foregroundStyle(.textMuted)
                        .accessibilityIdentifier("boostStatus")
                }
            }
        case .history:
            Section {
                NavigationLink(value: SettingsRoute.boostHistory) {
                    Text(Self.historyTitle).frame(minHeight: 44)
                }
                .accessibilityIdentifier("boostHistoryLink")
            }
        }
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

/// The default sender name of each boost (musicindex ADR 0145 R-ABOUT-5 items 6 to 8). A valid edit applies at once
/// (ADR 0058 items 17 and 18).
private struct SenderNameSettingsSection: View {
    @State private var senderName = BoostSettings().senderName
    @State private var senderError: String?

    var body: some View {
        Section {
            SenderNameField(name: $senderName).accessibilityIdentifier("boostSenderField")
            if let senderError { Text(senderError).foregroundStyle(Color.danger) }
        } footer: {
            Text(BoostTextNotice.senderNameFooter).foregroundStyle(.textMuted).accessibilityIdentifier("senderNameFooter")
        }
        .keyboardDismissal(.part)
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

/// The field **Your name** with a label that stays visible (musicindex ADR 0145 R-ABOUT-5 item 8). The label is
/// beside the field. It is above the field with a prompt, or at an accessibility text size.
struct SenderNameField: View {
    @Binding var name: String
    var prompt: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @FocusState private var isFocused: Bool

    var body: some View {
        let stacks = prompt != nil || dynamicTypeSize.isAccessibilitySize
        let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout())
        layout {
            Text(BoostTextNotice.senderNameLabel)
                .font(prompt == nil ? .body : .footnote)
                .foregroundStyle(prompt == nil ? Color.primary : Color.textMuted)
                .accessibilityHidden(true)
            TextField(BoostTextNotice.senderNameLabel, text: $name, prompt: Text(verbatim: prompt ?? ""))
                .multilineTextAlignment(stacks ? .leading : .trailing)
                .focused($isFocused)
                .accessibilityLabel(BoostTextNotice.senderNameLabel)
        }
        // A tap on the label also starts the edit.
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
    }
}

/// ADR 0058 items 17 and 18: each field stores the value of a valid edit at once.
private struct EachBoostSettingsSection: View {
    @State private var amount = String(BoostSettings().amountSats)
    @State private var message = BoostSettings().message
    @State private var amountError: String?
    @State private var messageError: String?
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Section {
            HStack {
                TextField(EachBoostField.amount.title, text: $amount)
                    .keyboardType(.numberPad)
                    .accessibilityIdentifier("boostAmountField")
                Text(unitWord(appText("%lld|sats", count: Int(amount) ?? 0))).foregroundStyle(.textMuted)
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
        } header: {
            Text("Each boost").foregroundStyle(.textMuted)
        } footer: {
            // musicindex ADR 0145 R-ABOUT-5 item 2 (item P4).
            Text(BoostTextNotice.eachBoostFooter).foregroundStyle(.textMuted).accessibilityIdentifier("eachBoostFooter")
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
    }
}
#endif
