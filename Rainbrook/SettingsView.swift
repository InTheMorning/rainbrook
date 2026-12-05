#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

@MainActor
struct SettingsView: View {
    /// The station that the editor sheet shows. ADR 0017 §The station list.
    private struct EditorTarget: Identifiable {
        let id = UUID()
        /// Nil for a new station.
        let station: Station?
    }

    @ObservedObject var player: RadioPlayer
    let relayStatus: EventStreamStatus?
    let boostStatus: String?
    @State private var draft: StreamSettingsDraft
    @State private var stations: [Station]
    @State private var selectedID: UUID?
    @State private var editorTarget: EditorTarget?
    @StateObject private var wallet = WalletSettingsModel()
    @Environment(\.dismiss) private var dismiss

    init(player: RadioPlayer, relayStatus: EventStreamStatus?, boostStatus: String?) {
        self.player = player
        self.relayStatus = relayStatus
        let store = StationStore()
        _stations = State(initialValue: store.stations)
        _selectedID = State(initialValue: store.selectedID)
        self.boostStatus = boostStatus
        let boostSettings = BoostSettings()
        _draft = State(initialValue: StreamSettingsDraft(
            chimeEnabled: ChimeSetting().isEnabled,
            dailyLimit: SpendingLimitStore().limit.daily,
            streamQuality: StreamQualitySetting().quality,
            hlsBuffer: HLSBufferSetting().buffer,
            boostEnabled: boostSettings.isEnabled,
            boostAmountText: String(boostSettings.amountSats),
            boostMessage: boostSettings.message,
            boostSenderName: boostSettings.senderName,
            boostAppName: boostSettings.appName,
            boostMinimumPlaySecondsText: String(boostSettings.minimumPlaySeconds),
            liveBlocks: boostSettings.liveBlocks,
            stationsAndLiveItems: boostSettings.stationsAndLiveItems,
            oncePerSongEachDay: boostSettings.oncePerSongEachDay,
            episodesWithoutSongs: boostSettings.episodesWithoutSongs,
            thenPlayStation: QueueSettings().thenPlayStation
        ))
    }

    var body: some View {
        NavigationStack {
            Form {
                stationsSection

                Section {
                    Toggle("Chime while connecting", isOn: $draft.chimeEnabled)
                        .accessibilityIdentifier("chimeToggle")
                    Toggle("Then play the station", isOn: $draft.thenPlayStation)
                        .accessibilityIdentifier("thenPlayStationToggle")
                    Picker("Stream quality", selection: $draft.streamQuality) {
                        ForEach(StreamQuality.allCases, id: \.self) { quality in
                            Text(quality.label).tag(quality)
                        }
                    }
                    .accessibilityIdentifier("streamQualityPicker")
                    Picker("HLS buffer", selection: $draft.hlsBuffer) {
                        ForEach(HLSBuffer.allCases, id: \.self) { buffer in
                            Text(buffer.label).tag(buffer)
                        }
                    }
                    .accessibilityIdentifier("hlsBufferPicker")
                    // ADR 0022 §The playback log.
                    NavigationLink("Playback log") {
                        PlaybackLogView()
                    }
                    .accessibilityIdentifier("playbackLogLink")
                } footer: {
                    Text("The chime plays until the stream starts. High, Medium and Low each play one fixed bitrate, with no jumps after a network gap. A change applies at the next Play. This applies to HLS streams. A larger HLS buffer survives a longer network problem, but you hear the stream later. A buffer change applies at the next Play.")
                }

                WalletSettingsView(
                    model: wallet,
                    dailyLimit: $draft.dailyLimit,
                    boostEnabled: $draft.boostEnabled,
                    boostAmountText: $draft.boostAmountText,
                    boostMessage: $draft.boostMessage,
                    boostSenderName: $draft.boostSenderName,
                    boostAppName: $draft.boostAppName,
                    boostMinimumPlaySecondsText: $draft.boostMinimumPlaySecondsText,
                    liveBlocks: $draft.liveBlocks,
                    stationsAndLiveItems: $draft.stationsAndLiveItems,
                    oncePerSongEachDay: $draft.oncePerSongEachDay,
                    boostStatus: boostStatus
                )

                versionSection
            }
            .keyboardDismissal(.screen)
            .navigationTitle("Settings")
            .sheet(item: $editorTarget, onDismiss: reloadStations) { target in
                StationEditorView(station: target.station)
            }
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await wallet.load()
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(!draft.canSave)
                        .accessibilityIdentifier("saveStream")
                }
            }
        }
    }

    // MARK: - Version

    /// musicindex ADR 0083 R-VERSION-4: one line with the build values at the end of Settings. The text can be
    /// selected, and Copy copies the line for a bug report.
    private var versionSection: some View {
        let line = AppBuildValues.current.versionLine
        return Section {
            HStack {
                Text(line)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
                    .accessibilityIdentifier("versionLine")
                Spacer()
                Button("Copy") {
                    UIPasteboard.general.string = line
                }
                .buttonStyle(.borderless)
                .accessibilityIdentifier("copyVersionLine")
            }
        }
    }

    // MARK: - Stations

    /// ADR 0017 §The station list.
    private var stationsSection: some View {
        Section {
            if stations.isEmpty {
                Text("Add a station to play.")
                    .foregroundStyle(.secondary)
            }
            ForEach(stations) { station in
                stationRow(station)
            }
            .onDelete(perform: deleteStations)
            Button("Add Station") {
                editorTarget = EditorTarget(station: nil)
            }
            .disabled(stations.count >= StationStore.maximumCount)
            .accessibilityIdentifier("addStation")
        } header: {
            Text("Stations")
        } footer: {
            if let relayMessage = RelayStatusText.message(for: relayStatus) {
                Text(relayMessage)
                    .accessibilityIdentifier("trackInfoStatus")
            }
        }
    }

    private func stationRow(_ station: Station) -> some View {
        let isSelected = station.id == selectedID
        return HStack {
            Button {
                play(station)
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(station.name)
                            .foregroundStyle(.primary)
                        Text(station.stream.host ?? station.stream.absoluteString)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            Button {
                editorTarget = EditorTarget(station: station)
            } label: {
                Label("Edit \(station.name)", systemImage: "info.circle")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
        }
    }

    /// Selects the station, closes the sheet and starts playback.
    /// The start of playback reads the live value address of the station (task stations-task-003).
    private func play(_ station: Station) {
        StationStore().select(id: station.id)
        selectedID = station.id
        dismiss()
        // ADR 0034 §A station and a live item: a tap on a station starts the station, also after a queue item.
        player.playStationFromControls()
    }

    /// A delete of the selected station stops the playback.
    private func deleteStations(at offsets: IndexSet) {
        let store = StationStore()
        let ids = offsets.map { stations[$0].id }
        let deletesSelected = ids.contains { $0 == store.selectedID }
        for id in ids {
            store.delete(id: id)
        }
        if deletesSelected {
            player.stop()
        }
        reloadStations()
    }

    private func reloadStations() {
        let store = StationStore()
        stations = store.stations
        selectedID = store.selectedID
    }

    // MARK: - Save

    private func save() {
        ChimeSetting().isEnabled = draft.chimeEnabled
        QueueSettings().thenPlayStation = draft.thenPlayStation
        SpendingLimitStore().setDailyLimit(draft.dailyLimit)
        // ADR 0020 §Stream quality: the app reads the setting at the next Play.
        StreamQualitySetting().quality = draft.streamQuality
        // ADR 0020 §The HLS live offset: AVPlayer reads the offset when a stream starts.
        HLSBufferSetting().buffer = draft.hlsBuffer
        let boostSettings = BoostSettings()
        boostSettings.isEnabled = draft.boostEnabled
        boostSettings.liveBlocks = draft.liveBlocks
        boostSettings.stationsAndLiveItems = draft.stationsAndLiveItems
        boostSettings.oncePerSongEachDay = draft.oncePerSongEachDay
        boostSettings.episodesWithoutSongs = draft.episodesWithoutSongs
        if let amount = BoostSettings.parseAmount(draft.boostAmountText) {
            boostSettings.amountSats = amount
        }
        if let minimumPlaySeconds = BoostSettings.parseMinimumPlaySeconds(draft.boostMinimumPlaySecondsText) {
            boostSettings.minimumPlaySeconds = minimumPlaySeconds
        }
        boostSettings.message = draft.boostMessage
        boostSettings.senderName = draft.boostSenderName
        boostSettings.appName = draft.boostAppName
        dismiss()
    }
}
#endif
