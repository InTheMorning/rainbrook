#if os(iOS)
import MusicIndexFFI
import SwiftUI
import UIKit
import RainbrookCore

/// The shared history section of ADR 0048 items 57 and 58.
/// On the boost sheet, `closedRow` makes **Boost history** one closed row that a tap opens (ADR 0048 item 57).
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
                    Text("Boost history").frame(minHeight: 44, alignment: .leading)
                }
            } else {
                entries
            }
        } header: {
            if !closedRow { Text("Boost history") }
        } footer: {
            Text(boostHistoryFooter())
        }
        .onChange(of: openedEntryID, initial: true) { _, id in
            guard let id else { return }
            // ADR 0048 item 54: after Send, the new entry is open.
            listOpen = true
            expandedEntries.insert(id)
        }
    }

    @ViewBuilder private var entries: some View {
        if boost.history.isEmpty {
            Text("No boosts yet.").foregroundStyle(.secondary)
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

/// ADR 0048 items 57 and 58: the color of a result mark. The mark and the word stay, so the color is an added sign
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
            if let artist = entry.artist { Text(artist).foregroundStyle(.secondary) }
            Text(Date(timeIntervalSince1970: TimeInterval(entry.dateSeconds)), format: .dateTime).foregroundStyle(.secondary)
            HStack {
                Text(entry.kind == .auto ? "Auto" : "Manual")
                Spacer()
                Text(boostCountText(count: entry.amountSats, singular: "sat", plural: "sats"))
            }
            HStack(spacing: 4) {
                Text(boostHistoryEntryMark(result: boostEntryResult(entry: entry))).foregroundStyle(Color.boostResult(boostEntryResult(entry: entry)))
                Text(boostHistoryResultWords(entry: entry))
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
                    Text(part.name ?? "Recipient").font(.headline)
                    Text("\((Double(part.msat) / 1000).formatted(.number.precision(.fractionLength(0...3)))) \(part.msat == 1000 ? "sat" : "sats")")
                    HStack(spacing: 4) {
                        Text(boostHistoryPartMark(result: part.result)).foregroundStyle(Color.boostResult(part.result))
                        Text(boostHistoryPartLabel(result: part.result))
                    }
                    Text(kindText(for: part)).foregroundStyle(.secondary)
                    if let reason = boostHistoryReasonText(part: part) {
                        Text(reason).foregroundStyle(.secondary)
                    }
                    if part.attempts > 1 {
                        Text("\(part.attempts) attempts").foregroundStyle(.secondary)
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

    private func kindText(for part: BoostPartResult) -> String {
        guard part.kind == .lightningAddress else { return "Keysend" }
        guard let path = boostHistoryPathText(part: part) else { return "Lightning address" }
        return "Lightning address, \(path.lowercased())"
    }
}
#endif
