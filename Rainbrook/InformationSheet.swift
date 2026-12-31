#if os(iOS)
import MusicIndexFFI
import RainbrookCore
import SwiftUI

struct InformationSheet: View {
    let information: MusicIndexFFI.InformationSheet?
    var trackView: TrackInformationView?
    var trackTitle: String?
    var retry: (() -> Void)?
    let open: (BrowserRoute) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let title = information?.subjectTitle ?? trackTitle {
                    Text(title).font(.headline).accessibilityAddTraits(.isHeader)
                }
                if let information {
                    if let links = information.links { InformationLinksSection(links: links) }
                    if let payments = information.payments { InformationPaymentsSection(payments: payments, open: openRoute) }
                    if let credits = information.credits { InformationCreditsSection(credits: credits, open: openRoute) }
                } else {
                    loadState
                }
            }
            .navigationTitle(information?.title ?? trackView?.title ?? appText("Information"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private var loadState: some View {
        switch trackView?.state {
        case .failed(let text, _):
            Text(text).foregroundStyle(.textMuted)
            if let label = trackView?.retryText, let retry {
                Button(label, action: retry)
            }
        case .idle:
            if let text = trackView?.emptyText { Text(text).foregroundStyle(.textMuted) }
        case .loading, .paused, nil:
            ProgressView().accessibilityLabel("Loading")
        }
    }

    private func openRoute(_ route: BrowserRoute) {
        open(route)
        dismiss()
    }
}

private struct InformationLinksSection: View {
    let links: InformationLinks
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Section(mutedTitle: links.title) {
            ForEach(Array(links.rows.enumerated()), id: \.offset) { _, row in
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                layout {
                    ExternalInformationLink(title: row.label, address: row.url)
                        .buttonStyle(.borderless)
                    InformationCopyButton(address: row.copyText, label: appText("Copy"))
                }
            }
            if let title = links.supportTitle {
                Text(title).font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
            }
            ForEach(Array(links.supportLinks.enumerated()), id: \.offset) { _, link in
                SupportLinkRow(link: link)
            }
        }
    }
}

private struct InformationPaymentsSection: View {
    let payments: InformationPayments
    let open: (BrowserRoute) -> Void

    var body: some View {
        let labels = PaymentRecipientLabels(copy: payments.copyLabel, type: payments.typeLabel,
                                            customKey: payments.customKeyLabel, customValue: payments.customValueLabel)
        Section(mutedTitle: payments.title) {
            if let note = payments.note { Text(note).foregroundStyle(.textMuted) }
            if let fromRelease = payments.fromRelease { Text(fromRelease).foregroundStyle(.textMuted) }
            ForEach(Array(payments.blocks.enumerated()), id: \.offset) { _, block in
                Text(block.label).font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
                if let emptyText = block.emptyText {
                    Text(emptyText).foregroundStyle(.textMuted)
                } else {
                    InformationPaymentRoutes(routes: block.routes, labels: labels)
                }
            }
            if let title = payments.timeSplitsTitle {
                Text(title).font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
            }
            ForEach(Array(payments.timeSplits.enumerated()), id: \.offset) { _, split in
                VStack(alignment: .leading, spacing: 4) {
                    Text(split.rangeText).font(.subheadline.bold())
                    if let label = split.blockLabel { Text(label).foregroundStyle(.textMuted) }
                }
                .accessibilityElement(children: .combine)
                switch split.recipients {
                case .local(let routes):
                    InformationPaymentRoutes(routes: routes, labels: labels)
                case .remote(let title, let artist, let imageUrl, let percentage, _, let start, let status, let target):
                    InformationRouteRow(target: target, open: open) {
                        HStack(alignment: .top) {
                            BrowserArtwork(cover: Cover(imageUrl, source: .index), color: ColorTokens.track)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(title).font(.headline)
                                if let artist { Text(artist).foregroundStyle(.textMuted) }
                                Text(percentage).monospacedDigit()
                                if let start { Text(start).foregroundStyle(.textMuted) }
                                if let status, status != title { Text(status).foregroundStyle(.textMuted) }
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct InformationCreditsSection: View {
    let credits: InformationCredits
    let open: (BrowserRoute) -> Void

    var body: some View {
        Section(mutedTitle: credits.title) {
            ForEach(Array(credits.rows.enumerated()), id: \.offset) { _, row in
                VStack(alignment: .leading, spacing: 4) {
                    InformationRouteRow(target: row.target, open: open) {
                        HStack(alignment: .top) {
                            if let cover = Cover(row.imageUrl, source: .index) {
                                BrowserArtwork(cover: cover, color: ColorTokens.person)
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    LinkStateDot(marker: row.marker, color: ColorTokens.person)
                                    Text(row.name).font(.headline)
                                }
                                if let role = row.roleText { Text(role).foregroundStyle(.textMuted) }
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityValue(row.marker == .none ? "" : row.label)
                        .accessibilityHint(row.helpText)
                        .help(row.helpText)
                    }
                    if let label = row.npubLabel, let address = row.npubUrl, let url = URL(string: address) {
                        Link(label, destination: url)
                            .buttonStyle(.borderless)
                            .frame(minHeight: 44)
                    }
                }
            }
        }
    }
}

private struct InformationRouteRow<Label: View>: View {
    let target: SearchListRowTarget?
    let open: (BrowserRoute) -> Void
    @ViewBuilder let label: () -> Label

    var body: some View {
        if let target {
            Button {
                open(target.route)
            } label: {
                HStack {
                    label()
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.forward").foregroundStyle(.textMuted).accessibilityHidden(true)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        } else {
            label()
        }
    }
}

struct TrackInformationSheet: View {
    let subject: TrackInformationSubject
    let title: String
    let client: MusicIndexClient
    let open: (BrowserRoute) -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var runner: ListRunner<TrackInformation>?
    @State private var view: TrackInformationView?

    var body: some View {
        InformationSheet(information: view?.sheet, trackView: view, trackTitle: title, retry: retry, open: open)
            .task { await load() }
            .onChange(of: scenePhase) {
                if let runner { Task { await runner.sendState(of: .shared) } }
            }
    }

    private func load() async {
        let runner = ListRunner(list: TrackInformation(baseUrl: client.base.absoluteString), http: client.http)
        self.runner = runner
        await withTaskCancellationHandler {
            await runner.sendState(of: .shared)
            if !Task.isCancelled { await runner.openInformation(subject, client: client) }
            for await view in await runner.views {
                guard !Task.isCancelled else { break }
                self.view = view
            }
        } onCancel: {
            Task {
                await runner.send(.closed)
                await runner.stop()
            }
        }
    }

    private func retry() {
        guard let runner else { return }
        Task { await runner.openInformation(subject, client: client) }
    }
}
#endif
