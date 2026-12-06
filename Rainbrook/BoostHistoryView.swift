#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// The shared history section of ADR 0040 items 57 and 58.
@MainActor
struct BoostHistoryList: View {
    @EnvironmentObject private var boost: BoostModel
    var openedEntryID: UUID?
    @State private var expandedEntries: Set<UUID> = []

    var body: some View {
        Section {
            if boost.history.isEmpty {
                Text("No boosts yet.").foregroundStyle(.secondary)
            }
            ForEach(boost.history) { entry in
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
        } header: {
            Text("Boost history")
        } footer: {
            Text(BoostSheetText.historyFooter())
        }
        .onChange(of: openedEntryID, initial: true) { _, id in
            if let id { expandedEntries.insert(id) }
        }
    }
}

private struct BoostHistoryRow: View {
    let entry: BoostHistoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(entry.title).font(.headline)
            if let artist = entry.artist { Text(artist).foregroundStyle(.secondary) }
            Text(entry.date, format: .dateTime).foregroundStyle(.secondary)
            HStack {
                Text(entry.kind == .auto ? "Auto" : "Manual")
                Spacer()
                Text("\(entry.amountSats) sats")
            }
            Text(BoostHistoryText.resultLine(for: entry))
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
                    Text("\((Double(part.msat) / 1000).formatted(.number.precision(.fractionLength(0...3)))) sats")
                    Text("\(mark(for: part.result)) \(BoostHistoryText.label(for: part.result))")
                    Text(kindText(for: part)).foregroundStyle(.secondary)
                    if let reason = BoostHistoryText.reason(for: part) {
                        Text(reason).foregroundStyle(.secondary)
                    }
                    if part.attempts > 1 {
                        Text("\(part.attempts) attempts").foregroundStyle(.secondary)
                    }
                }
            }
            if let message = entry.message, !message.isEmpty { Text(message) }
            if entry.hasRetryableParts {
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

    private func mark(for result: BoostPaymentResult) -> String {
        switch result {
        case .confirmed: "✓"
        case .failed: "✕"
        case .unknown: "?"
        }
    }

    private func kindText(for part: BoostPartResult) -> String {
        guard part.kind == .lightningAddress else { return "Keysend" }
        guard let path = BoostHistoryText.path(for: part) else { return "Lightning address" }
        return "Lightning address, \(path.lowercased())"
    }
}
#endif
