#if os(iOS)
import SwiftUI
import RainbrookCore

/// musicindex ADR 0145 R-ABOUT-1: the About screen of the Settings root.
struct AboutView: View {
    var body: some View {
        List {
            Section {
                ForEach(AboutScreen.rows, id: \.kind) { row in
                    if let url = row.url {
                        Link(destination: url) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(row.title).foregroundStyle(.primary)
                                    if let value = row.value {
                                        Text(value).font(.footnote).foregroundStyle(Color.textMuted)
                                    }
                                }
                                Spacer()
                                Image(systemName: row.kind == .contentConcern ? "envelope" : "arrow.up.forward")
                                    .font(.footnote)
                                    .foregroundStyle(.textMuted)
                                    .accessibilityHidden(true)
                            }
                            .frame(minHeight: 44)
                        }
                        .accessibilityIdentifier(row.accessibilityID)
                    } else {
                        NavigationLink(value: SettingsRoute.licenses) {
                            Text(row.title).frame(minHeight: 44)
                        }
                        .accessibilityIdentifier(row.accessibilityID)
                    }
                }
            } footer: {
                Text(AboutScreen.footer).foregroundStyle(.textMuted).accessibilityIdentifier("aboutFooter")
            }
        }
        .navigationTitle(AboutScreen.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// musicindex ADR 0145 R-ABOUT-3: the Licenses screen.
struct LicensesView: View {
    var body: some View {
        List(Licenses.all) { entry in
            NavigationLink(value: SettingsRoute.license(entry.id)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.title)
                    Text(entry.license).font(.footnote).foregroundStyle(.textMuted)
                }
                .frame(minHeight: 44, alignment: .leading)
            }
            .accessibilityIdentifier("licenseRow-\(entry.id)")
        }
        .navigationTitle(Licenses.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// musicindex ADR 0145 R-ABOUT-3 items 1 to 3: the license texts of one row of the Licenses screen.
struct LicenseView: View {
    let id: String

    var body: some View {
        let entry = Licenses.all.first { $0.id == id }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if let entry {
                    Text(entry.license).font(.headline)
                    if let source = entry.sourceAddress {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Source").font(.subheadline).foregroundStyle(.textMuted)
                            Text(source).font(.footnote).textSelection(.enabled)
                        }
                    }
                    ForEach(Array(entry.texts.enumerated()), id: \.offset) { _, text in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(text.title).font(.subheadline).foregroundStyle(.textMuted)
                            Text(text.body).font(.caption.monospaced()).textSelection(.enabled)
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle(entry?.title ?? Licenses.title)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("licenseText")
    }
}
#endif
