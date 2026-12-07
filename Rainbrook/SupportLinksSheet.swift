#if os(iOS)
import MusicIndexFFI
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// ADR 0031 rules 14 to 16: one row for each link. A tap opens the link in the default browser.
struct SupportLinksSheet: View {
    let title: String
    let links: [RelaySupportLink]
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(Array(links.enumerated()), id: \.offset) { _, link in
                Button {
                    if let url = URL(string: link.url) { openURL(url) }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(link.shownText)
                                .foregroundStyle(.primary)
                            // ADR 0031 rule 15: a row with a label also shows the host name.
                            if link.label != nil, let host = URL(string: link.url)?.host {
                                Text(host)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }
            }
            .navigationTitle("Links of \(title)")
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

#endif
