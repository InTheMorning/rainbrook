#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// The boost sheet keeps the target from the time it opens (ADR 0047 §Manual boost).
@MainActor
struct BoostSheet: View {
    @ObservedObject private var boost: BoostModel
    @State private var target: ManualBoostTarget?
    @State private var overrideTargets: [BoostOverrideSheet.Target]
    let autoBoostLine: String?
    @State private var amountText = String(BoostSettings().amountSats)
    @State private var message = ""
    @State private var isSending = false
    @State private var resultText: String?
    @State private var entryID: String?
    @State private var autoBoostSheet: BoostAutoBoostSheet?
    @State private var autoBoostValue = Self.storedAutoBoostValue()
    @State private var overrides = BoostOverrides().all
    @Environment(\.dismiss) private var dismiss

    init(
        boost: BoostModel, overrideTargets: [BoostOverrideSheet.Target] = [], autoBoostLine: String? = nil
    ) {
        self.boost = boost
        _overrideTargets = State(initialValue: overrideTargets)
        self.autoBoostLine = autoBoostLine
        _target = State(initialValue: boost.manualTarget)
    }

    private var amount: Int? { boostParseAmount(text: amountText).map(Int.init) }

    var body: some View {
        let preview = boost.manualPreview(target: target, amountSats: amount ?? 0)
        NavigationStack {
            Form {
                if let target {
                    Section {
                        Text(target.title).font(.headline)
                        if !target.artist.isEmpty { Text(target.artist).foregroundStyle(.secondary) }
                    }
                }
                BoostSendSection(
                    amountText: $amountText, message: $message, preview: preview,
                    isSending: isSending, resultText: resultText, send: send
                )
                BoostAutoBoostSection(
                    targets: overrideTargets, line: autoBoostLine, boost: boost,
                    settingsValue: autoBoostValue, overrides: overrides, sheet: $autoBoostSheet
                )
                if !preview.shares.isEmpty {
                    BoostPaymentsSection(
                        routes: BoostRoutes(shares: preview.shares),
                        footer: target.map { BoostSheetText.paymentsFooter(target: $0, amountSats: amount ?? 0) } ?? ""
                    )
                }
                BoostHistoryList(openedEntryID: entryID, closedRow: true)
            }
            .environmentObject(boost)
            .keyboardDismissal(.screen)
            .sheet(item: $autoBoostSheet, onDismiss: reloadAutoBoost) { sheet in
                switch sheet {
                case .override(let target): BoostOverrideSheet(targets: [target])
                case .settings:
                    SettingsView(boostStatus: boost.status, opensAutoBoost: true).environmentObject(boost)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
                reloadAutoBoost()
            }
            .navigationTitle("Boost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isSending || resultText != nil ? "Close" : "Cancel") { dismiss() }
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }

    private func reloadAutoBoost() {
        autoBoostValue = Self.storedAutoBoostValue()
        overrides = BoostOverrides().all
    }

    private static func storedAutoBoostValue() -> String {
        let settings = BoostSettings()
        return BoostSheetText.autoBoostSettingsValue(enabled: settings.isEnabled, amountSats: settings.amountSats)
    }

    private func send() {
        guard let amount, !isSending, resultText == nil else { return }
        isSending = true
        let boost = self.boost
        let target = self.target
        let message = self.message
        Task {
            let outcome = await boost.sendManualBoost(target: target, amountSats: amount, message: message)
            resultText = outcome.text
            entryID = outcome.entryID
            isSending = false
        }
    }
}

private struct BoostSendSection: View {
    @Binding var amountText: String
    @Binding var message: String
    let preview: ManualBoostPreview
    let isSending: Bool
    let resultText: String?
    let send: () -> Void

    var body: some View {
        Section {
            if let resultText {
                Text(resultText).accessibilityIdentifier("manualBoostResult")
            } else {
                HStack {
                    TextField("Amount", text: $amountText).keyboardType(.numberPad)
                        .accessibilityIdentifier("manualBoostAmountField")
                    Text("sats").foregroundStyle(.secondary)
                }
                .frame(minHeight: 44)
                if boostParseAmount(text: amountText).map(Int.init) == nil {
                    Text("Enter 1 to 100,000 sats.").foregroundStyle(Color.danger)
                }
                TextField("Message", text: $message, axis: .vertical)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("manualBoostMessageField")
                    .onChange(of: message) { _, value in
                        if value.count > BoostSettings.maxMessageLength {
                            message = String(value.prefix(BoostSettings.maxMessageLength))
                        }
                    }
                Text(BoostSheetText.routingFeeEstimate(preview: preview))
                    .font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("manualBoostRoutingFee")
                Button(action: send) {
                    HStack {
                        if isSending { ProgressView() }
                        Text(BoostSheetText.sendButton(amountSats: boostParseAmount(text: amountText).map(Int.init) ?? 0))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(isSending || boostParseAmount(text: amountText).map(Int.init) == nil)
                .accessibilityIdentifier("sendBoostButton")
            }
        }
        .disabled(isSending)
    }
}
#endif
