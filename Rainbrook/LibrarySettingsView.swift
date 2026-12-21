#if os(iOS)
import SwiftUI
import RainbrookCore

/// ADR 0058 item 22: the Library screen. Each change is stored at once (item 16).
struct LibrarySettingsView: View {
    @State private var downloadWhatYouAdd = DownloadWhatYouAddSetting().isEnabled

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $downloadWhatYouAdd) {
                    Text("Download what you add")
                    Text("Downloads each release and track that you add to the Library.")
                }
                .accessibilityIdentifier("downloadWhatYouAddToggle")
            }
        }
        .onChange(of: downloadWhatYouAdd) { _, value in DownloadWhatYouAddSetting().isEnabled = value }
        .navigationTitle("Library")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
