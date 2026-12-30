#if os(iOS)
import MusicIndexFFI
import SwiftUI
import UIKit
import RainbrookCore

/// The shared history section of ADR 0058 items 57 and 58.
/// On the boost sheet, `closedRow` makes **Boost history** one closed row that a tap opens (ADR 0058 item 57).
@MainActor
struct BoostHistoryList: View {
    @EnvironmentObject private var boost: BoostModel
    var openedEntryID: String?
    var closedRow = false
    @State private var expandedEntries: Set<String> = []
    @State private var listOpen = false

    var body: some View {
        Section {
            if closedRow {
                DisclosureGroup(isExpanded: $listOpen) {
                    entries
                } label: {
                    Text("Boost history").foregroundStyle(.textMuted).frame(minHeight: 44, alignment: .leading)
                }
            } else {
                entries
            }
        } header: {
            if !closedRow { Text("Boost history").foregroundStyle(.textMuted) }
        } footer: {
            Text(boostHistoryFooter(language: appLanguage)).foregroundStyle(.textMuted)
        }
        .onChange(of: openedEntryID, initial: true) { _, id in
            guard let id else { return }
            // ADR 0058 item 54: after Send, the new entry is open.
            listOpen = true
            expandedEntries.insert(id)
        }
    }

    @ViewBuilder private var entries: some View {
        if boost.history.isEmpty {
            Text("No boosts yet.").foregroundStyle(.textMuted)
        }
        ForEach(boost.history, id: \.id) { entry in
            DisclosureGroup(isExpanded: Binding(
                get: { expandedEntries.contains(entry.id) },
                set: { expanded in
                    if expanded { expandedEntries.insert(entry.id) }
                    else { expandedEntries.remove(entry.id) }
                }
            )) {
                BoostHistoryPayments(entry: entry)
            } label: {
                BoostHistoryRow(entry: entry)
                    .frame(minHeight: 44, alignment: .leading)
            }
        }
    }
}

/// ADR 0058 items 57 and 58: the color of a result mark. The mark and the word stay, so the color is an added sign
/// (musicindex ADR 0068 R-STATUS-1). Failed uses the `danger` token. musicindex-assets has no token for the other
/// results, so they use system colors.
extension Color {
    static func boostResult(_ result: BoostEntryResult) -> Color {
        switch result {
        case .confirmed: Color(uiColor: .systemGreen)
        case .partlyFailed: Color(uiColor: .systemOrange)
        case .failed: .danger
        case .notKnownYet: Color(uiColor: .systemGray)
        }
    }

    static func boostResult(_ result: BoostPaymentResult) -> Color {
        switch result {
        case .confirmed: boostResult(BoostEntryResult.confirmed)
        case .failed: boostResult(BoostEntryResult.failed)
        case .unknown: boostResult(BoostEntryResult.notKnownYet)
        }
    }
}

private struct BoostHistoryRow: View {
    let entry: BoostHistoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.title).font(.headline)
            if let artist = entry.artist { Text(artist).foregroundStyle(.textMuted) }
            Text(Date(timeIntervalSince1970: TimeInterval(entry.dateSeconds)), format: .dateTime.locale(appLocale)).foregroundStyle(.textMuted)
            HStack {
                Text(entry.kind == .auto ? "Auto" : "Manual")
                Spacer()
                Text(boostCountText(count: entry.amountSats, unit: .sat, language: appLanguage))
            }
            HStack(spacing: 4) {
                Text(boostHistoryEntryMark(result: boostEntryResult(entry: entry))).foregroundStyle(Color.boostResult(boostEntryResult(entry: entry)))
                Text(boostHistoryResultWords(entry: entry, language: appLanguage))
            }
        }
        .font(.subheadline)
        .accessibilityElement(children: .combine)
    }
}

@MainActor
private struct BoostHistoryPayments: View {
    let entry: BoostHistoryEntry
    @EnvironmentObject private var boost: BoostModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(entry.parts.enumerated()), id: \.offset) { _, part in
                VStack(alignment: .leading, spacing: 4) {
                    Text(part.name ?? appText("Recipient")).font(.headline)
                    Text(boostSatsLabel(msat: part.msat, language: appLanguage))
                    HStack(spacing: 4) {
                        Text(boostHistoryPartMark(result: part.result)).foregroundStyle(Color.boostResult(part.result))
                        Text(boostHistoryPartLabel(result: part.result, language: appLanguage))
                    }
                    Text(boostHistoryPathText(part: part, language: appLanguage)).foregroundStyle(.textMuted)
                    if let reason = boostHistoryReasonText(part: part, language: appLanguage) {
                        Text(reason).foregroundStyle(.textMuted)
                    }
                    if part.attempts > 1 {
                        Text(appText("%lld attempts", count: Int(part.attempts))).foregroundStyle(.textMuted)
                    }
                }
            }
            if let message = entry.message, !message.isEmpty { Text(message) }
            if boostEntryHasRetryableParts(entry: entry) {
                Button("Retry") {
                    Task { await boost.retry(entryID: entry.id) }
                }
                .frame(minWidth: 44, minHeight: 44)
                .disabled(boost.retryingEntries.contains(entry.id))
                .accessibilityIdentifier("boostRetryButton")
            }
        }
        .font(.subheadline)
        .padding(.vertical, 8)
    }
}
#endif
