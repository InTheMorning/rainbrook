#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// The queue screen as a sheet of the full player (ADR 0040 item 39).
@MainActor
struct QueueView: View {
    @ObservedObject var player: RadioPlayer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            QueueList(player: player)
                .navigationTitle("Up Next")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
        }
    }
}

/// The list of the queue (ADR 0034). The sheet of the player and the Queue segment of the Playlists tab show it.
@MainActor
struct QueueList: View {
    @ObservedObject var player: RadioPlayer

    var body: some View {
        List {
            Section {
                if let current = player.queue.current {
                    QueueItemRow(item: current)
                }
            }
            UpNextSection(player: player)
            Section {
                let remaining = player.queue.context.dropFirst((player.queue.contextPosition ?? -1) + 1)
                ForEach(remaining) { item in
                    QueueItemRow(item: item)
                }
            } header: {
                VStack(alignment: .leading) {
                    Text("Playing from")
                    if let title = player.queue.contextTitle {
                        Text(title)
                    }
                }
                .textCase(nil)
            }
            QueueHistorySection(items: player.queue.history)
        }
    }
}

private struct QueueHistorySection: View {
    let items: [QueueItem]

    private struct Entry: Identifiable {
        struct ID: Hashable {
            let itemID: UUID
            let occurrence: Int
        }
        let id: ID
        let item: QueueItem
    }

    private var entries: [Entry] {
        var counts: [UUID: Int] = [:]
        return items.reversed().map { item in
            let occurrence = counts[item.id, default: 0]
            counts[item.id] = occurrence + 1
            return Entry(id: Entry.ID(itemID: item.id, occurrence: occurrence), item: item)
        }.reversed()
    }

    var body: some View {
        Section {
            ForEach(entries) { entry in
                QueueItemRow(item: entry.item)
            }
        } header: {
            Text("History").textCase(nil)
        }
    }
}

private struct QueueItemRow: View {
    let item: QueueItem

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(item.title)
                if let artist = item.artist {
                    Text(artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let duration = item.durationSeconds {
                Text(PlayTimeText.text(seconds: duration))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .accessibilityLabel(PlayTimeText.spoken(seconds: duration))
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

@MainActor
private struct UpNextSection: View {
    @ObservedObject var player: RadioPlayer
    @State private var draggedID: UUID?
    @State private var insertionIndex: Int?

    var body: some View {
        Section {
            if player.queue.upNext.isEmpty {
                Text("Play Next and Add to Queue put a track here.")
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
            } else {
                ForEach(player.queue.upNext) { item in
                    ReorderRow(
                        item: item,
                        items: player.queue.upNext,
                        draggedID: $draggedID,
                        insertionIndex: $insertionIndex,
                        move: player.moveUpNext
                    ) { QueueItemRow(item: item) }
                    .accessibilityAdjustableAction { direction in
                        guard let index = player.queue.upNext.firstIndex(where: { $0.id == item.id }) else { return }
                        switch direction {
                        case .increment:
                            if index + 1 < player.queue.upNext.count {
                                player.moveUpNext(from: IndexSet(integer: index), to: index + 2)
                            }
                        case .decrement:
                            if index > 0 { player.moveUpNext(from: IndexSet(integer: index), to: index - 1) }
                        @unknown default: break
                        }
                    }
                }
                .onDelete(perform: player.removeUpNext)
            }
        } header: {
            HStack {
                Text("Up Next")
                Spacer()
                if !player.queue.upNext.isEmpty {
                    Button("Clear", action: player.clearUpNext)
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .textCase(nil)
        }
        .onChange(of: player.queue.upNext) { _, _ in
            draggedID = nil
            insertionIndex = nil
        }
    }
}

#endif
