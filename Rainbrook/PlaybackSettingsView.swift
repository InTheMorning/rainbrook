#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// ADR 0040 items 22 and 23: the Playback screen. Each change is stored at once (item 16).
struct PlaybackSettingsView: View {
    @State private var chimeEnabled = ChimeSetting().isEnabled
    @State private var thenPlayStation = QueueSettings().thenPlayStation
    @State private var downloadWhatYouAdd = DownloadWhatYouAddSetting().isEnabled
    @State private var streamQuality = StreamQualitySetting().quality
    @State private var hlsBuffer = HLSBufferSetting().buffer

    var body: some View {
        Form {
            Section {
                Toggle("Chime while connecting", isOn: $chimeEnabled)
                    .accessibilityIdentifier("chimeToggle")
                Toggle("Then play the station", isOn: $thenPlayStation)
                    .accessibilityIdentifier("thenPlayStationToggle")
                Toggle("Download what you add", isOn: $downloadWhatYouAdd)
                Picker("Stream quality", selection: $streamQuality) {
                    ForEach(StreamQuality.allCases, id: \.self) { quality in
                        Text(quality.label).tag(quality)
                    }
                }
                .accessibilityIdentifier("streamQualityPicker")
                Picker("HLS buffer", selection: $hlsBuffer) {
                    ForEach(HLSBuffer.allCases, id: \.self) { buffer in
                        Text(buffer.label).tag(buffer)
                    }
                }
                .accessibilityIdentifier("hlsBufferPicker")
            } footer: {
                Text("The chime plays until the stream starts. Download what you add also downloads each release and track that you add to the Library. High, Medium and Low each play one fixed bitrate, with no jumps after a network gap. A change applies at the next Play. This applies to HLS streams. A larger HLS buffer survives a longer network problem, but you hear the stream later. A buffer change applies at the next Play.")
            }
        }
        .onChange(of: chimeEnabled) { _, value in ChimeSetting().isEnabled = value }
        .onChange(of: thenPlayStation) { _, value in QueueSettings().thenPlayStation = value }
        .onChange(of: downloadWhatYouAdd) { _, value in DownloadWhatYouAddSetting().isEnabled = value }
        .onChange(of: streamQuality) { _, value in StreamQualitySetting().quality = value }
        .onChange(of: hlsBuffer) { _, value in HLSBufferSetting().buffer = value }
        .navigationTitle("Playback")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
