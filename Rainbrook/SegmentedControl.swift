#if os(iOS)
import SwiftUI
import UIKit
import RainbrookCore

struct SegmentedControl<Value: Hashable>: View {
    @Binding var selection: Value
    let segments: [(value: Value, title: String)]

    var accessibilityName: ((Value) -> String)? = nil
    /// musicindex ADR 0149 R-PODSEARCH-1 item 7: the search scopes are one row that scrolls sideways. Each segment
    /// has the width of its own label, and the row moves the selected segment into view.
    var scrolls = false
    var scrollsWhenLabelsDoNotFit = false

    /// R-PODSEARCH-1 item 8: the width of the fade at an edge with a segment out of view.
    private static var fadeWidth: CGFloat { 32 }
    @State private var contentFrame: CGRect = .zero
    @State private var rowWidth: CGFloat = 0
    @State private var availableWidth: CGFloat?
    @ScaledMetric(relativeTo: .subheadline) private var labelPointSize = 15.0
    private var fadesAtStart: Bool { contentFrame.minX < -0.5 }
    private var fadesAtEnd: Bool { contentFrame.maxX > rowWidth + 0.5 }

    var body: some View {
        if scrollsWhenLabelsDoNotFit {
            control
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { availableWidth = $0 }
        } else {
            control
        }
    }

    private var labelsNeedScroll: Bool {
        guard scrollsWhenLabelsDoNotFit, let availableWidth else { return false }
        let font = UIFont.systemFont(ofSize: labelPointSize, weight: .semibold)
        let widths = segments.map { Double(($0.title as NSString).size(withAttributes: [.font: font]).width) }
        return !LibraryPresentation.segmentsFit(labelWidths: widths,
                                                rowWidth: Double(availableWidth) - 2 * ColorTokens.segmentedTrackSpace)
    }

    @ViewBuilder
    private var control: some View {
        if scrolls || labelsNeedScroll {
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    tray(fixedWidths: false)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("segmentRow")) } action: {
                            contentFrame = $0
                        }
                }
                .coordinateSpace(name: "segmentRow")
                .scrollIndicators(.hidden)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { rowWidth = $0 }
                // musicindex ADR 0149 R-PODSEARCH-1 item 8: an edge with a segment out of view fades from the tray
                // fill over the page background to transparent. A row that fits its width has no fade.
                .overlay { edgeFades.allowsHitTesting(false) }
                // The UI test reads the fades from this identifier. VoiceOver does not read it.
                .accessibilityIdentifier("segment-row fade-start=\(fadesAtStart) fade-end=\(fadesAtEnd)")
                // The center anchor shows the full selected segment. At the first and the last segment, the row stops
                // at its edge. With no anchor, the row stopped before the selected label became bold and wider.
                .onAppear { reader.scrollTo(selection, anchor: .center) }
                .onChange(of: selection) { _, shown in
                    withAnimation { reader.scrollTo(shown, anchor: .center) }
                }
            }
        } else {
            tray(fixedWidths: true)
                // A segment cannot become wider. Above this text size a label does not fit, and a long press shows it
                // in large text.
                .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
    }

    private var edgeFades: some View {
        HStack(spacing: 0) {
            if fadesAtStart { edgeFade(startPoint: .leading, endPoint: .trailing) }
            Spacer(minLength: 0)
            if fadesAtEnd { edgeFade(startPoint: .trailing, endPoint: .leading) }
        }
        .clipShape(RoundedRectangle(cornerRadius: ColorTokens.segmentedTrackRadius))
    }

    /// The fade color is the tray fill over the page background. `fillSoft` is partly transparent, so alone it does not
    /// cover the text below it. The mask goes from opaque at the edge to transparent over the fade width.
    private func edgeFade(startPoint: UnitPoint, endPoint: UnitPoint) -> some View {
        ZStack {
            Color(uiColor: .systemBackground)
            Color(token: ColorTokens.fillSoft)
        }
        .mask(LinearGradient(colors: [.black, .clear], startPoint: startPoint, endPoint: endPoint))
        .frame(width: Self.fadeWidth)
    }

    private func tray(fixedWidths: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(segments, id: \.value) { segment in
                Button { selection = segment.value } label: {
                    label(segment.title, fixedWidths: fixedWidths)
                        .font(.subheadline.weight(selection == segment.value ? .semibold : .medium))
                        .foregroundStyle(selection == segment.value ? Color.primary : Color.textMuted)
                        .frame(maxWidth: fixedWidths ? .infinity : nil, minHeight: 44)
                        .background {
                            if selection == segment.value { SelectedSegmentFill() }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .id(segment.value)
                .accessibilityShowsLargeContentViewer { Text(segment.title) }
                .accessibilityLabel(accessibilityName?(segment.value) ?? segment.title)
                .accessibilityAddTraits(selection == segment.value ? .isSelected : [])
            }
        }
        .padding(ColorTokens.segmentedTrackSpace)
        .background(Color(token: ColorTokens.fillSoft), in: RoundedRectangle(cornerRadius: ColorTokens.segmentedTrackRadius))
    }

    @ViewBuilder
    private func label(_ title: String, fixedWidths: Bool) -> some View {
        if fixedWidths {
            ViewThatFits(in: .horizontal) {
                Text(title).padding(.horizontal, ColorTokens.segmentedLabelSpace)
                Text(title).padding(.horizontal, ColorTokens.segmentedMinimumLabelSpace)
                // ADR 0041 item 7 gives each segment the same width, so a long label shrinks and stays on one line.
                Text(title)
                    .lineLimit(1)
                    .minimumScaleFactor(ColorTokens.segmentedMinimumLabelScale)
                    .padding(.horizontal, ColorTokens.segmentedMinimumLabelSpace)
            }
        } else {
            // The row scrolls, so a label keeps its full width and its full text.
            Text(title).lineLimit(1).fixedSize().padding(.horizontal, ColorTokens.segmentedLabelSpace)
        }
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
