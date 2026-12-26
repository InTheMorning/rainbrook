#if os(iOS)
import SwiftUI

@MainActor
struct ReorderRow<Content: View>: View {
    /// ADR 0044 item 43 puts the handle at the left side. musicindex ADR 0171 R-QUEUELOOK-1 puts it at the right side of
    /// a row of the queue screen.
    var handleEdge = HorizontalEdge.leading
    @ViewBuilder let content: () -> Content

    var body: some View {
        // The empty space around the icon of a target separates it from the parts before it.
        HStack(spacing: handleEdge == .trailing ? 0 : nil) {
            if handleEdge == .leading { handle }
            content()
            if handleEdge == .trailing { handle }
        }
    }

    /// The handle shows that the row can move.
    private var handle: some View {
        Image(systemName: "line.3.horizontal")
            .font(.body)
            .foregroundStyle(.secondary)
            .frame(width: 44, height: 44)
            // A larger icon goes out of its target.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .contentShape(Rectangle())
            .accessibilityLabel("Reorder")
    }
}
#endif
