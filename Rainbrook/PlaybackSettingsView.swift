#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// ADR 0058 items 22 and 23: the Playback screen. Each change is stored at once (item 16).
struct PlaybackSettingsView: View {
    @AppStorage(QueueSettings.playButtonKey) private var playButton = PlayButtonAction.play
    @AppStorage(SeekBarLook.key) private var seekBarLook = SeekBarLook.initial
    @State private var chimeEnabled = ChimeSetting().isEnabled
    @State private var endAction = QueueSettings().endAction
    @State private var streamQuality = StreamQualitySetting().quality
    @State private var hlsBuffer = HLSBufferSetting().buffer

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $chimeEnabled) {
                    Text("Chime while connecting")
                    Text("Plays a sound until the stream starts.")
                }
                .accessibilityIdentifier("chimeToggle")
                Picker(selection: $endAction) {
                    ForEach([QueueEndAction.stop, .playStation, .repeatContext], id: \.self) { action in
                        Text(queueEndActionLabel(action: action, language: appLanguage)).tag(action)
                    }
                } label: {
                    Text("At end of queue")
                    Text("What plays after the last track of the queue.")
                }
                .accessibilityIdentifier("queueEndPicker")
                Picker(selection: $playButton) {
                    ForEach(PlayButtonAction.allCases, id: \.self) { action in
                        Text(action.title).tag(action)
                    }
                } label: {
                    Text("Play button")
                    Text("Sets what a tap on the large button of a page does. Press and hold the button to choose Play, Play Next or Add to Queue.")
                }
                .accessibilityIdentifier("playButtonPicker")
                Picker(selection: $seekBarLook) {
                    ForEach(SeekBarLook.allCases, id: \.self) { look in
                        Text(look.title).tag(look)
                    }
                } label: {
                    Text("Seek bar")
                    Text("Colors shows the sound of the track in the seek bar.")
                }
                .accessibilityIdentifier("seekBarPicker")
                Picker(selection: $streamQuality) {
                    ForEach(StreamQuality.allCases, id: \.self) { quality in
                        Text(quality.label).tag(quality)
                    }
                } label: {
                    Text("Stream quality")
                    Text("Sets one fixed bitrate for HLS streams. Applies at the next Play.")
                }
                .accessibilityIdentifier("streamQualityPicker")
                Picker(selection: $hlsBuffer) {
                    ForEach(HLSBuffer.allCases, id: \.self) { buffer in
                        Text(buffer.label).tag(buffer)
                    }
                } label: {
                    Text("HLS buffer")
                    Text("A larger buffer survives a longer network gap, but you hear the stream later. Applies at the next Play.")
                }
                .accessibilityIdentifier("hlsBufferPicker")
            }
        }
        .onChange(of: chimeEnabled) { _, value in ChimeSetting().isEnabled = value }
        .onChange(of: endAction) { _, value in
            QueueSettings().endAction = value
            RadioPlayer.shared.endActionChanged()
        }
        .onChange(of: streamQuality) { _, value in StreamQualitySetting().quality = value }
        .onChange(of: hlsBuffer) { _, value in HLSBufferSetting().buffer = value }
        .navigationTitle("Playback")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
