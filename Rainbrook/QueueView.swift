#if os(iOS)
import SwiftUI
import UniformTypeIdentifiers
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct QueueView: View {
    @ObservedObject var player: RadioPlayer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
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

private enum QueueDrag {
    static let itemType = UTType(exportedAs: "org.rainbrook.queue-item")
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
                    UpNextRow(
                        item: item,
                        items: player.queue.upNext,
                        draggedID: $draggedID,
                        insertionIndex: $insertionIndex,
                        move: player.moveUpNext
                    )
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

@MainActor
private struct UpNextRow: View {
    let item: QueueItem
    let items: [QueueItem]
    @Binding var draggedID: UUID?
    @Binding var insertionIndex: Int?
    let move: (IndexSet, Int) -> Void
    @State private var rowHeight: CGFloat = 44

    private var index: Int { items.firstIndex(where: { $0.id == item.id }) ?? 0 }

    var body: some View {
        HStack {
            // ADR 0034 §The shared interface rules: the drag starts at the left handle.
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .onDrag {
                    draggedID = item.id
                    insertionIndex = nil
                    return NSItemProvider(
                        item: Data(item.id.uuidString.utf8) as NSData,
                        typeIdentifier: QueueDrag.itemType.identifier
                    )
                }
                .accessibilityLabel("Reorder")
            QueueItemRow(item: item)
        }
        .background {
            GeometryReader { geometry in
                Color.clear
                    .onAppear { rowHeight = geometry.size.height }
                    .onChange(of: geometry.size.height) { _, height in rowHeight = height }
            }
        }
        .overlay(alignment: .top) {
            if draggedID != nil, insertionIndex == index {
                Rectangle().fill(.tint).frame(height: 2)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottom) {
            if draggedID != nil, index == items.count - 1, insertionIndex == items.count {
                Rectangle().fill(.tint).frame(height: 2)
                    .accessibilityHidden(true)
            }
        }
        .onDrop(of: [QueueDrag.itemType], delegate: QueueDropDelegate(
            items: items, index: index, rowHeight: rowHeight,
            draggedID: $draggedID, insertionIndex: $insertionIndex, move: move
        ))
        .accessibilityElement(children: .combine)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                if index + 1 < items.count { move(IndexSet(integer: index), index + 2) }
            case .decrement:
                if index > 0 { move(IndexSet(integer: index), index - 1) }
            @unknown default: break
            }
        }
    }
}

private struct QueueDropDelegate: DropDelegate {
    let items: [QueueItem]
    let index: Int
    let rowHeight: CGFloat
    @Binding var draggedID: UUID?
    @Binding var insertionIndex: Int?
    let move: (IndexSet, Int) -> Void

    func validateDrop(info: DropInfo) -> Bool {
        guard let draggedID else { return false }
        return items.contains { $0.id == draggedID }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard validateDrop(info: info) else { return DropProposal(operation: .forbidden) }
        insertionIndex = index + (info.location.y > rowHeight / 2 ? 1 : 0)
        return DropProposal(operation: .move)
    }

    func dropExited(info: DropInfo) {
        insertionIndex = nil
    }

    func performDrop(info: DropInfo) -> Bool {
        defer {
            draggedID = nil
            insertionIndex = nil
        }
        guard let draggedID, let source = items.firstIndex(where: { $0.id == draggedID }) else { return false }
        let destination = index + (info.location.y > rowHeight / 2 ? 1 : 0)
        move(IndexSet(integer: source), destination)
        return true
    }
}
#endif
