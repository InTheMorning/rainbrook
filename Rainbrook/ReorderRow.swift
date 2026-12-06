#if os(iOS)
import SwiftUI
import UniformTypeIdentifiers

private enum QueueDrag {
    static let itemType = UTType(exportedAs: "org.rainbrook.queue-item")
}

@MainActor
struct ReorderRow<Item: Identifiable, Content: View>: View where Item.ID == UUID {
    let item: Item
    let items: [Item]
    @Binding var draggedID: UUID?
    @Binding var insertionIndex: Int?
    let move: (IndexSet, Int) -> Void
    @ViewBuilder let content: () -> Content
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
            content()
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
        .onDrop(of: [QueueDrag.itemType], delegate: ReorderDropDelegate(
            items: items, index: index, rowHeight: rowHeight,
            draggedID: $draggedID, insertionIndex: $insertionIndex, move: move
        ))
        .accessibilityElement(children: .combine)
    }
}

private struct ReorderDropDelegate<Item: Identifiable>: DropDelegate where Item.ID == UUID {
    let items: [Item]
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
