#if os(iOS)
import SwiftUI

/// musicindex ADR 0164 R-EXPLICIT-5: the mark of an explicit item. It stays in view after a long title.
struct ExplicitMark: View {
    @ScaledMetric(relativeTo: .caption2) private var inset = 3.0

    var body: some View {
        Text(verbatim: "E")
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, inset)
            .padding(.vertical, inset / 2)
            .overlay {
                RoundedRectangle(cornerRadius: inset).strokeBorder(lineWidth: 1)
            }
            .foregroundStyle(.secondary)
            .fixedSize()
            .layoutPriority(1)
            .accessibilityLabel("Explicit")
    }
}

struct ExplicitTitle: View {
    let title: Text
    let isExplicit: Bool

    var body: some View {
        if isExplicit {
            HStack(alignment: .lastTextBaseline, spacing: 4) {
                title
                ExplicitMark()
            }
            .accessibilityElement(children: .combine)
        } else {
            title
        }
    }
}
#endif
