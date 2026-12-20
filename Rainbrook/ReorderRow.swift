#if os(iOS)
import SwiftUI

@MainActor
struct ReorderRow<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack {
            // ADR 0044 item 43: The left handle shows that the row can move.
            Image(systemName: "line.3.horizontal")
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .accessibilityLabel("Reorder")
            content()
        }
    }
}
#endif
