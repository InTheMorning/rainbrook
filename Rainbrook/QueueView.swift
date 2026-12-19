#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The queue screen as a sheet of the full player (ADR 0048 item 39).
@MainActor
struct QueueView: View {
    @ObservedObject var player: RadioPlayer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            QueueList(player: player)
                .undoPill(priority: 2)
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

/// The list of the queue (ADR 0034). The Up Next sheet of the player shows it.
@MainActor
struct QueueList: View {
    @ObservedObject var player: RadioPlayer

    private var durations: [Int?] {
        let queue = player.queueView
        return ([queue.current].compactMap { $0 } + queue.upNext + queue.context + queue.history)
            .map { $0.durationSeconds.map { Int($0) } }
    }

    var body: some View {
        List {
            Section {
                if let current = player.queueView.current {
                    QueueItemRow(item: current)
                }
            }
            UpNextSection(player: player)
            Section {
                let remaining = player.queueView.context.dropFirst(player.queueView.contextPosition.map { Int($0) + 1 } ?? 0)
                ForEach(remaining) { item in
                    QueueItemRow(item: item)
                }
            } header: {
                VStack(alignment: .leading) {
                    Text("Playing from")
                    if let title = player.queueView.contextTitle {
                        Text(title)
                    }
                }
                .textCase(nil)
            }
            QueueHistorySection(items: player.queueView.history)
        }
        .durationColumn(for: durations)
        .libraryRowActions(player: player)
    }
}

private struct QueueHistorySection: View {
    let items: [QueueItem]

    private struct Entry: Identifiable {
        struct ID: Hashable {
            let itemID: String
            let occurrence: Int
        }
        let id: ID
        let item: QueueItem
    }

    private var entries: [Entry] {
        var counts: [String: Int] = [:]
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
    /// An item can be in the context and in the history with one ID. Each occurrence has its own row.
    @State private var anchorID = UUID().uuidString

    // ADR 0044 item 51: the queue shows the shared track row.
    var body: some View {
        TrackRowLabel(trackGuid: item.trackGuid, title: item.title, subtitle: item.artist ?? "",
                      cover: item.cover, duration: item.durationSeconds.map { Int($0) },
                      addTarget: LibraryAdd(.track(feedGuid: item.feedGuid, trackGuid: item.trackGuid)), anchorID: anchorID)
            .libraryRowFailure(anchorID: anchorID)
    }
}

@MainActor
private struct UpNextSection: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    @ObservedObject var player: RadioPlayer
    @State private var draggedID: String?
    @State private var insertionIndex: Int?

    private func remove(_ offsets: IndexSet) {
        let items = offsets.filter(player.queueView.upNext.indices.contains).map {
            IndexedQueueItem(index: $0, item: player.queueView.upNext[$0])
        }
        guard !items.isEmpty else { return }
        player.removeUpNext(at: offsets)
        undoCenter.removed(Removal(item: .track, title: items[0].item.title, count: UInt32(clamping: items.count)),
                           undo: .upNext(items))
    }

    var body: some View {
        Section {
            if player.queueView.upNext.isEmpty {
                Text("Play Next and Add to Queue put a track here.")
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
            } else {
                ForEach(player.queueView.upNext) { item in
                    ReorderRow(
                        item: item,
                        items: player.queueView.upNext,
                        draggedID: $draggedID,
                        insertionIndex: $insertionIndex,
                        move: player.moveUpNext
                    ) { QueueItemRow(item: item) }
                    .accessibilityAdjustableAction { direction in
                        guard let index = player.queueView.upNext.firstIndex(where: { $0.id == item.id }) else { return }
                        switch direction {
                        case .increment:
                            if index + 1 < player.queueView.upNext.count {
                                player.moveUpNext(from: IndexSet(integer: index), to: index + 2)
                            }
                        case .decrement:
                            if index > 0 { player.moveUpNext(from: IndexSet(integer: index), to: index - 1) }
                        @unknown default: break
                        }
                    }
                }
                .onDelete(perform: remove)
            }
        } header: {
            HStack {
                Text("Up Next")
                Spacer()
                if !player.queueView.upNext.isEmpty {
                    Button("Clear") { remove(IndexSet(player.queueView.upNext.indices)) }
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .textCase(nil)
        }
        .onChange(of: player.queueView.upNext) { _, _ in
            draggedID = nil
            insertionIndex = nil
        }
    }
}

#endif
