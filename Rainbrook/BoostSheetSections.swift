#if os(iOS)
import SwiftUI
import UIKit
import RainbrookCore

struct BoostPaymentsSection: View {
    let routes: BoostRoutes
    let footer: String

    var body: some View {
        Section {
            BoostRoutesBar(segments: routes.segments)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(routes.accessibilityName)
            Text(routes.namesLine)
                .font(.callout).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            ForEach(routes.groups, id: \.title) { group in
                Text(group.title.uppercased()).font(.footnote.bold()).tracking(0.6).foregroundStyle(.secondary)
                if group.rows.isEmpty { Text(group.emptyText).foregroundStyle(.secondary) }
                ForEach(Array(group.rows.enumerated()), id: \.offset) { _, row in
                    BoostRouteRow(row: row)
                }
            }
        } header: {
            Text("Payments")
        } footer: {
            Text(footer)
        }
    }
}

// musicindex ADR 0082 R-ROUTES-1 item 6 and R-ROUTES-4 item 3 give the sizes of the bars.
private enum BoostRouteSize {
    static let height: CGFloat = 8
    static let gap: CGFloat = 2
    static let minimum: CGFloat = 3
    static let stripe: CGFloat = 2
    static let meterWidth: CGFloat = 64
    static let meterHeight: CGFloat = 6
}

private struct BoostRoutesBar: View {
    let segments: [BoostRoutes.Segment]

    var body: some View {
        GeometryReader { geometry in
            let available = max(0, geometry.size.width - CGFloat(max(0, segments.count - 1)) * BoostRouteSize.gap)
            let widths = segmentWidths(available: available)
            HStack(spacing: BoostRouteSize.gap) {
                ForEach(Array(segments.enumerated()), id: \.offset) { index, segment in
                    BoostShareFill(fee: segment.fee)
                        .frame(width: widths[index])
                        .help(segment.name)
                }
            }
            .clipShape(Capsule())
        }
        .frame(height: BoostRouteSize.height)
    }

    private func segmentWidths(available: CGFloat) -> [CGFloat] {
        let minimum = min(BoostRouteSize.minimum, available / CGFloat(max(1, segments.count)))
        var widths = Array(repeating: CGFloat.zero, count: segments.count)
        var remaining = Array(segments.indices)
        var space = available
        while !remaining.isEmpty {
            let total = remaining.reduce(0.0) { $0 + segments[$1].fraction }
            let small = remaining.filter { space * segments[$0].fraction / max(total, 0.000001) < minimum }
            if small.isEmpty {
                for index in remaining { widths[index] = space * segments[index].fraction / max(total, 0.000001) }
                break
            }
            for index in small { widths[index] = minimum }
            space -= CGFloat(small.count) * minimum
            remaining.removeAll { small.contains($0) }
        }
        return widths
    }
}

private struct BoostShareFill: View {
    let fee: Bool

    var body: some View {
        Color(token: ColorTokens.share)
            .overlay {
                if fee {
                    Canvas { context, size in
                        var stripes = Path()
                        for x in stride(from: -size.height, through: size.width, by: BoostRouteSize.stripe * 2) {
                            stripes.move(to: CGPoint(x: x, y: size.height))
                            stripes.addLine(to: CGPoint(x: x + size.height, y: 0))
                        }
                        // musicindex ADR 0082 R-ROUTES-1 item 5: the stripes have the share track color.
                        context.stroke(stripes, with: .color(Color(token: ColorTokens.shareTrack)), lineWidth: BoostRouteSize.stripe)
                    }
                }
            }
            .clipped()
    }
}

private struct BoostRouteRow: View {
    let row: BoostRoutes.Row
    @State private var copied = false
    @State private var copyID: UUID?

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    Text(row.fullAddress).font(.callout.monospaced()).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Button(copied ? "Copied" : "Copy") {
                        UIPasteboard.general.string = row.fullAddress
                        copied = true
                        copyID = UUID()
                    }
                    .buttonStyle(.borderless)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel(copied ? "Copied" : "Copy address")
                }
                LabeledContent("Type", value: row.typeText)
                Text(row.sharesText)
                if let key = row.share.destination.customKey { LabeledContent("Custom key", value: key) }
                if let value = row.share.destination.customValue { LabeledContent("Custom value", value: value) }
                if let feeText = row.feeText { Text(feeText) }
            }
            .font(.callout)
            .padding(8)
            .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(row.name).fontWeight(.bold).lineLimit(1).truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    GeometryReader { geometry in
                        // musicindex ADR 0082 R-ROUTES-4 item 3: the share track color and the share color.
                        Capsule().fill(Color(token: ColorTokens.shareTrack))
                            .overlay(alignment: .leading) {
                                Capsule().fill(Color(token: ColorTokens.share))
                                    .frame(width: geometry.size.width * row.fraction)
                            }
                    }
                    .frame(width: BoostRouteSize.meterWidth, height: BoostRouteSize.meterHeight)
                    .accessibilityHidden(true)
                    Text(row.percentageText + (row.fee ? " fee" : ""))
                        .monospacedDigit()
                        .frame(width: 90, alignment: .trailing)
                }
                HStack {
                    Text(row.shortAddress).font(.callout.monospaced()).foregroundStyle(.secondary)
                        .lineLimit(1).truncationMode(.tail).help(row.fullAddress)
                    Spacer(minLength: 8)
                    Text("\(row.satsText) sats").font(.callout)
                }
            }
            .frame(minHeight: 44)
            .accessibilityElement(children: .combine)
        }
        .disclosureGroupStyle(BoostRouteDisclosureStyle())
        .task(id: copyID) {
            guard copyID != nil else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            copied = false
        }
    }
}

private struct BoostRouteDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                configuration.isExpanded.toggle()
            } label: {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: configuration.isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption).frame(width: 12).accessibilityHidden(true)
                    configuration.label
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(configuration.isExpanded ? "Expanded" : "Collapsed")
            if configuration.isExpanded { configuration.content }
        }
    }
}

@MainActor
struct BoostAutoBoostSection: View {
    let targets: [BoostOverrideSheet.Target]
    let line: String?
    @ObservedObject var boost: BoostModel
    @State private var selectedTarget: BoostOverrideSheet.Target?
    @State private var showingSettings = false
    @State private var settings = BoostSettings()
    @State private var overrides = BoostOverrides()

    var body: some View {
        Section {
            if let line {
                if let target = targets.first {
                    Button { selectedTarget = target } label: {
                        Text(line)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Auto-boost")
                } else {
                    Text(line).frame(minHeight: 44)
                }
            }
            if let result = boost.autoBoostResultLine {
                Text(result).frame(minHeight: 44)
            }
            ForEach(targets) { target in
                Button { selectedTarget = target } label: {
                    LabeledContent(
                        BoostSheetText.overrideTitle(for: target.target),
                        value: BoostSheetText.overrideValue(for: overrides.choice(for: target.target))
                    )
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Button { showingSettings = true } label: {
                LabeledContent("Auto-boost settings", value: BoostSheetText.autoBoostSettingsValue(
                    enabled: settings.isEnabled, amountSats: settings.amountSats
                ))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } header: {
            Text("Auto-boost")
        } footer: {
            Text(BoostSheetText.autoBoostFooter())
        }
        .sheet(item: $selectedTarget, onDismiss: reload) { target in
            BoostOverrideSheet(targets: [target])
        }
        .sheet(isPresented: $showingSettings, onDismiss: reload) {
            SettingsView(boostStatus: boost.status, opensAutoBoost: true).environmentObject(boost)
        }
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in reload() }
    }

    private func reload() {
        settings = BoostSettings()
        overrides = BoostOverrides()
    }
}
#endif
