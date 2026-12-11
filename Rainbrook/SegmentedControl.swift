#if os(iOS)
import SwiftUI
import RainbrookCore

struct SegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let segments: [(value: Value, title: String)]

    var accessibilityName: ((Value) -> String)? = nil

    var body: some View {
        HStack(spacing: 0) {
            ForEach(segments, id: \.value) { segment in
                Button { selection = segment.value } label: {
                    ViewThatFits(in: .horizontal) {
                        Text(segment.title).padding(.horizontal, ColorTokens.segmentedLabelSpace)
                        Text(segment.title).padding(.horizontal, ColorTokens.segmentedMinimumLabelSpace)
                        // ADR 0041 item 7 gives each segment the same width, so a long label shrinks and stays on
                        // one line.
                        Text(segment.title)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, ColorTokens.segmentedMinimumLabelSpace)
                    }
                        .font(.subheadline.weight(selection == segment.value ? .semibold : .medium))
                        .foregroundStyle(selection == segment.value ? .primary : .secondary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background {
                            if selection == segment.value { SelectedSegmentFill() }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityShowsLargeContentViewer { Text(segment.title) }
                .accessibilityLabel(accessibilityName?(segment.value) ?? segment.title)
                .accessibilityAddTraits(selection == segment.value ? .isSelected : [])
            }
        }
        // A segment cannot become wider. Above this text size a label does not fit, and a long press shows it in large text.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .padding(ColorTokens.segmentedTrackSpace)
        .background(Color(token: ColorTokens.fillSoft), in: RoundedRectangle(cornerRadius: ColorTokens.segmentedTrackRadius))
    }
}

private struct SelectedSegmentFill: View {
    var body: some View {
        RoundedRectangle(cornerRadius: ColorTokens.segmentedSegmentRadius)
            .fill(LinearGradient(
                colors: [Color(token: ColorTokens.selectedTop), Color(token: ColorTokens.selectedBottom)],
                startPoint: .top, endPoint: .bottom
            ))
            .overlay {
                RoundedRectangle(cornerRadius: ColorTokens.segmentedSegmentRadius)
                    .strokeBorder(Color(token: ColorTokens.selectedEdge), lineWidth: 1)
            }
            .overlay(alignment: .top) {
                Color(token: ColorTokens.selectedHighlight).frame(height: 1).padding(.horizontal, ColorTokens.segmentedSegmentRadius)
            }
            .clipShape(RoundedRectangle(cornerRadius: ColorTokens.segmentedSegmentRadius))
    }
}
#endif
