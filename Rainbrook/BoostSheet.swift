#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// The boost sheet keeps the target from the time it opens (ADR 0047 §Manual boost).
@MainActor
struct BoostSheet: View {
    @ObservedObject private var boost: BoostModel
    @State private var kept: KeptManualTarget
    private let sheet: BoostModel.ManualSheet
    private var episode: BoostModel.EpisodeSheet? { sheet.episode }
    private var target: ManualBoostTarget? { kept.target }
    @State private var overrideTargets: [BoostOverrideSheet.Target]
    let autoBoostLine: String?
    @State private var amountText = String(BoostSettings().amountSats)
    @State private var message = ""
    /// The name of this boost only. A change does not change the stored name (musicindex ADR 0145 R-ABOUT-5 item 9).
    @State private var senderName = BoostSettings().senderName
    @State private var isSending = false
    @State private var resultText: String?
    @State private var entryID: String?
    @State private var autoBoostSheet: BoostAutoBoostSheet?
    @State private var autoBoostValue = Self.storedAutoBoostValue()
    @State private var overrides = BoostOverrides().all
    @Environment(\.dismiss) private var dismiss

    init(
        boost: BoostModel, sheet: BoostModel.ManualSheet, overrideTargets: [BoostOverrideSheet.Target] = [],
        autoBoostLine: String? = nil
    ) {
        self.boost = boost
        _overrideTargets = State(initialValue: overrideTargets)
        self.autoBoostLine = autoBoostLine
        _kept = State(initialValue: sheet.kept)
        self.sheet = sheet
    }

    private var amount: Int? { boostParseAmount(text: amountText).map(Int.init) }

    var body: some View {
        let preview = boost.manualPreview(target: kept, amountSats: amount ?? 0)
        NavigationStack {
            Form {
                if let target {
                    Section {
                        Text(target.title).font(.headline)
                        if !target.artist.isEmpty { Text(target.artist).foregroundStyle(.textMuted) }
                    }
                }
                if let note = kept.note {
                    Text(note).foregroundStyle(.textMuted)
                }
                if kept.episode == .reading {
                    ProgressView()
                }
                BoostSendSection(
                    amountText: $amountText, message: $message, senderName: $senderName, preview: preview,
                    canSend: target != nil, isSending: isSending, resultText: resultText, send: send
                )
                BoostAutoBoostSection(
                    targets: overrideTargets, line: autoBoostLine, boost: boost,
                    settingsValue: autoBoostValue, overrides: overrides, sheet: $autoBoostSheet
                )
                if !preview.shares.isEmpty {
                    BoostPaymentsSection(
                        routes: boostRoutes(shares: preview.shares, language: appLanguage),
                        footer: target.map { boostPaymentsFooter(target: $0, amountSats: Int64(amount ?? 0), language: appLanguage) } ?? ""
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
            .task {
                episode?.opened()
                refreshEpisodeTarget()
            }
            .onReceive(boost.episodeReads) { _ in refreshEpisodeTarget() }
            .navigationTitle("Boost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isSending || resultText != nil ? "Close" : "Cancel") { dismiss() }
                }
            }
        }
    }

    private func refreshEpisodeTarget() {
        guard let episode, kept.episode == .reading || kept.episode == .failed else { return }
        let next = episode.target
        if next != kept { kept = next }
    }

    private func reloadAutoBoost() {
        autoBoostValue = Self.storedAutoBoostValue()
        overrides = BoostOverrides().all
    }

    private static func storedAutoBoostValue() -> String {
        let settings = BoostSettings()
        return boostAutoBoostSettingsValue(enabled: settings.isEnabled, amountSats: Int64(settings.amountSats), language: appLanguage)
    }

    private func send() {
        guard target != nil, let amount, !isSending, resultText == nil else { return }
        isSending = true
        let boost = self.boost
        let kept = self.kept
        let message = self.message
        let senderName = self.senderName
        Task {
            let outcome = await boost.sendManualBoost(
                target: kept, sheet: sheet, amountSats: amount, message: message, senderName: senderName
            )
            resultText = outcome.text
            entryID = outcome.entryID
            isSending = false
        }
    }
}

private struct BoostSendSection: View {
    @Binding var amountText: String
    @Binding var message: String
    @Binding var senderName: String
    let preview: ManualBoostPreview
    let canSend: Bool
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
                    Text(unitWord(appText("%lld|sats", count: Int(amountText) ?? 0))).foregroundStyle(.textMuted)
                }
                .frame(minHeight: 44)
                if boostParseAmount(text: amountText).map(Int.init) == nil {
                    Text(boostAmountRangeText(language: appLanguage)).foregroundStyle(Color.danger)
                }
                TextField("Message", text: $message, axis: .vertical)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("manualBoostMessageField")
                    .onChange(of: message) { _, value in
                        let cut = boostCutMessage(text: value)
                        if cut != value { message = cut }
                    }
                SenderNameField(name: $senderName, prompt: BoostTextNotice.noSenderNamePrompt)
                    .accessibilityIdentifier("manualBoostSenderField")
                    .onChange(of: senderName) { _, value in
                        let cut = boostCutName(text: value)
                        if cut != value { senderName = cut }
                    }
                // musicindex ADR 0145 R-ABOUT-5 item 3 (item P5).
                Text(BoostTextNotice.sendFooter)
                    .font(.footnote).foregroundStyle(.textMuted)
                    .accessibilityIdentifier("manualBoostMessageNotice")
                Text(boostRoutingFeeEstimate(preview: preview, language: appLanguage))
                    .font(.footnote).foregroundStyle(.textMuted)
                    .accessibilityIdentifier("manualBoostRoutingFee")
                Button(action: send) {
                    HStack {
                        if isSending { ProgressView() }
                        Text(boostSendButton(amountSats: boostParseAmount(text: amountText) ?? 0, language: appLanguage))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canSend || isSending || boostParseAmount(text: amountText) == nil)
                .accessibilityIdentifier("sendBoostButton")
            }
        }
        .disabled(isSending)
    }
}
#endif
