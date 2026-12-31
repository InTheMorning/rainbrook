#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

struct LibrarySettingsView: View {
    @Binding var settings: DownloadSettings

    var body: some View {
        let view = downloadSettingsView(settings: settings, language: appLanguage)
        Form {
            group(view.music, settings: $settings.music)
            group(view.podcasts, settings: $settings.podcasts)
        }
        .navigationTitle("Library")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func group(_ view: DownloadSettingsGroupView, settings: Binding<DownloadTypeSettings>) -> some View {
        Section(view.heading) {
            Toggle(isOn: settings.autoDownload) {
                Text(view.autoDownloadLabel)
                Text(view.autoDownloadHelp)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Toggle(view.wifiOnlyLabel, isOn: settings.wifiOnly)
        }
    }
}
#endif
