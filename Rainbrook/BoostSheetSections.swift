#if os(iOS)
import MusicIndexFFI
import SwiftUI
import UIKit
import RainbrookCore

struct BoostPaymentsSection: View {
    let routes: BoostRoutes
    let footer: String

    var body: some View {
        Section {
            PaymentRoutesSummary(segments: routes.segments.map {
                .init(name: $0.name, fraction: $0.fraction, fee: $0.fee)
            }, accessibilityName: routes.accessibilityName, namesLine: routes.namesLine)
            ForEach(routes.groups, id: \.title) { group in
                PaymentGroupHeading(title: group.title, emptyText: group.rows.isEmpty ? group.emptyText : nil)
                ForEach(Array(group.rows.enumerated()), id: \.offset) { _, row in
                    PaymentRecipientRow(
                        row: PaymentRoute(name: row.name, fullAddress: row.fullAddress, shortAddress: row.shortAddress,
                                          typeText: row.typeText, sharesText: row.sharesText, percentageText: row.percentageText,
                                          feePercentageText: row.fee ? appText("%@ fee", row.percentageText) : nil,
                                          fraction: row.fraction, fee: row.fee, customKey: row.share.destination.customKey,
                                          customValue: row.share.destination.customValue),
                        labels: PaymentRecipientLabels(copy: appText("Copy"), type: appText("Type"),
                                                       customKey: appText("Custom key"), customValue: appText("Custom value")),
                        satsText: boostSatsLabel(msat: row.share.msat, language: appLanguage), feeText: row.feeText
                    )
                }
            }
        } header: {
            Text("Payments").foregroundStyle(.textMuted)
        } footer: {
            Text(footer).foregroundStyle(.textMuted)
        }
    }
}

struct InformationPaymentRoutes: View {
    let routes: PaymentRoutes
    let labels: PaymentRecipientLabels

    var body: some View {
        PaymentRoutesSummary(segments: routes.segments.map {
            .init(name: $0.name, fraction: $0.fraction, fee: $0.fee)
        }, accessibilityName: routes.accessibilityName, namesLine: routes.namesLine)
        ForEach(routes.groups, id: \.title) { group in
            PaymentGroupHeading(title: group.title, emptyText: group.rows.isEmpty ? group.emptyText : nil)
            ForEach(Array(group.rows.enumerated()), id: \.offset) { _, row in
                PaymentRecipientRow(row: row, labels: labels)
            }
        }
        if let feeNote = routes.feeNote { Text(feeNote).font(.footnote).foregroundStyle(.textMuted) }
    }
}

private struct PaymentRoutesSummary: View {
    let segments: [BoostRoutesBar.Segment]
    let accessibilityName: String
    let namesLine: String

    var body: some View {
        BoostRoutesBar(segments: segments)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityName)
        Text(namesLine)
            .font(.callout).foregroundStyle(.textMuted)
            .accessibilityHidden(true)
    }
}

private struct PaymentGroupHeading: View {
    let title: String
    let emptyText: String?

    var body: some View {
        Text(title.uppercased()).font(.footnote.bold()).tracking(0.6).foregroundStyle(.textMuted)
        if let emptyText { Text(emptyText).foregroundStyle(.textMuted) }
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
    struct Segment {
        let name: String
        let fraction: Double
        let fee: Bool
    }

    let segments: [Segment]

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
        // musicindex ADR 0082 R-ROUTES-1 item 5: a fee segment has 45 degree bands of the share color and the share
        // track color, each one stripe wide, as on musicindex.org. The share track color is translucent, so it fills
        // the segment, and the share stripes go on it.
        Color(token: fee ? ColorTokens.shareTrack : ColorTokens.share)
            .overlay {
                if fee {
                    Canvas { context, size in
                        var stripes = Path()
                        // The horizontal step 2 × stripe × √2 gives bands of one stripe at a right angle to the stripe.
                        let step = BoostRouteSize.stripe * 2 * 2.squareRoot()
                        for x in stride(from: -size.height, through: size.width, by: step) {
                            stripes.move(to: CGPoint(x: x, y: size.height))
                            stripes.addLine(to: CGPoint(x: x + size.height, y: 0))
                        }
                        context.stroke(stripes, with: .color(Color(token: ColorTokens.share)), lineWidth: BoostRouteSize.stripe)
                    }
                }
            }
            .clipped()
    }
}

struct PaymentRecipientLabels {
    let copy: String
    let type: String
    let customKey: String
    let customValue: String
}

struct InformationCopyButton: View {
    let address: String
    let label: String
    @State private var copied = false
    @State private var copyID: UUID?

    var body: some View {
        Button(copied ? appText("Copied") : label) {
            UIPasteboard.general.string = address
            copied = true
            copyID = UUID()
        }
        .buttonStyle(.borderless)
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(copied ? appText("Copied") : appText("Copy address"))
        .task(id: copyID) {
            guard copyID != nil else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            copied = false
        }
    }
}

private struct PaymentRecipientRow: View {
    let row: PaymentRoute
    let labels: PaymentRecipientLabels
    var satsText: String?
    var feeText: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var stacks: Bool { satsText == nil && dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) {
                let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(alignment: .top))
                layout {
                    Text(row.fullAddress).font(.callout.monospaced()).textSelection(.enabled).breaksWithNoHyphen()
                        .fixedSize(horizontal: false, vertical: true)
                    if !stacks { Spacer(minLength: 8) }
                    InformationCopyButton(address: row.fullAddress, label: labels.copy)
                }
                LabeledContent(labels.type, mutedValue: row.typeText)
                Text(row.sharesText)
                if let key = row.customKey { LabeledContent(labels.customKey, mutedValue: key) }
                if let value = row.customValue { LabeledContent(labels.customValue, mutedValue: value).breaksWithNoHyphen() }
                if let feeText { Text(feeText) }
            }
            .font(.callout)
            .padding(8)
            .background(Color(uiColor: .tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                let layout = stacks ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
                layout {
                    Text(row.name).fontWeight(.bold).lineLimit(stacks ? nil : 1).truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    GeometryReader { geometry in
                        Capsule().fill(Color(token: ColorTokens.shareTrack))
                            .overlay(alignment: .leading) {
                                Capsule().fill(Color(token: ColorTokens.share))
                                    .frame(width: geometry.size.width * row.fraction)
                            }
                    }
                    .frame(width: BoostRouteSize.meterWidth, height: BoostRouteSize.meterHeight)
                    .accessibilityHidden(true)
                    Text(row.feePercentageText ?? row.percentageText)
                        .monospacedDigit()
                        .frame(width: stacks ? nil : 90, alignment: .trailing)
                }
                HStack {
                    Text(row.shortAddress).font(.callout.monospaced()).foregroundStyle(.textMuted).breaksWithNoHyphen()
                        .lineLimit(stacks ? nil : 1).truncationMode(.tail).help(row.fullAddress)
                    if let satsText {
                        Spacer(minLength: 8)
                        Text(satsText).font(.callout)
                    }
                }
            }
            .frame(minHeight: 44)
            .accessibilityElement(children: .combine)
        }
        .disclosureGroupStyle(BoostRouteDisclosureStyle())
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

/// The sheets that the **Auto-boost** section opens (ADR 0058 item 56).
enum BoostAutoBoostSheet: Identifiable {
    case override(BoostOverrideSheet.Target)
    case settings

    var id: BoostOverrideTarget? {
        switch self {
        case .override(let target): target.id
        case .settings: nil
        }
    }
}

/// The owner of this section presents `sheet` from a view outside the rows. A `.sheet` on a `Section` in a `Form`
/// opened one sheet for the header, one for each row and one for the footer, and all of them closed
/// (operator report, 2026-12-10).
@MainActor
struct BoostAutoBoostSection: View {
    let targets: [BoostOverrideSheet.Target]
    let line: String?
    @ObservedObject var boost: BoostModel
    let settingsValue: String
    let overrides: [BoostOverride]
    @Binding var sheet: BoostAutoBoostSheet?

    var body: some View {
        Section {
            if let line {
                if let target = targets.first {
                    Button { sheet = .override(target) } label: {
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
                Button { sheet = .override(target) } label: {
                    LabeledContent(
                        boostOverrideTitle(target: target.target, language: appLanguage),
                        mutedValue: boostOverrideValue(choice: overrides.first { $0.target == target.target }?.choice, language: appLanguage)
                    )
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Button { sheet = .settings } label: {
                LabeledContent(appText("Auto-boost settings"), mutedValue: settingsValue)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } header: {
            Text("Auto-boost").foregroundStyle(.textMuted)
        } footer: {
            Text(boostAutoBoostFooter(language: appLanguage)).foregroundStyle(.textMuted)
        }
    }
}
#endif
