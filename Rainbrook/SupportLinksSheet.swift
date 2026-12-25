#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// ADR 0031 rules 14 to 16: one row for each link. A tap opens the link in the default browser.
struct SupportLinksSheet: View {
    let title: String
    let links: [RelaySupportLink]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Array(links.enumerated()), id: \.offset) { _, link in
                SupportLinkRow(link: link)
            }
            .navigationTitle(appText("Links of %@", title))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct SupportLinkRow: View {
    let link: RelaySupportLink

    var body: some View {
        ExternalInformationLink(title: link.shownText, address: link.url,
                                subtitle: link.label == nil ? nil : URL(string: link.url)?.host)
    }
}

struct ExternalInformationLink: View {
    let title: String
    let address: String
    var subtitle: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            if let url = URL(string: address) { openURL(url) }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary).multilineTextAlignment(.leading)
                    if let subtitle {
                        Text(subtitle).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                .breaksWithNoHyphen()
                Spacer()
                Image(systemName: "arrow.up.right")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
    }
}
#endif
