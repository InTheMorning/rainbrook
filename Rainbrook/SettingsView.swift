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
    @State private var streamQuality = StreamQualitySetting().quality
    @State private var autoBoostOn = BoostSettings().isEnabled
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
    }

    var body: some View {
        NavigationStack {
            List {
                stationsSection
                Section {
                    ForEach(SettingsRoot.rows(
                        streamQuality: streamQuality, walletConnected: walletConnected, autoBoostOn: autoBoostOn
                    ), id: \.kind) { row in
                        NavigationLink {
                            switch row.kind {
                            case .playback: PlaybackSettingsView()
                            case .wallet: WalletSettingsView(model: wallet)
                            case .boosts: BoostsSettingsView(wallet: wallet, boostStatus: boostStatus)
                            case .diagnostics: DiagnosticsSettingsView()
                            }
                        } label: {
                            HStack {
                                Text(row.title)
                                Spacer()
                                if let value = row.value {
                                    Text(value).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                } footer: {
                    Text("Each change applies at once.")
                }
                versionSection
            }
            .onAppear(perform: reloadValues)
            .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
                reloadValues()
            }
            .navigationTitle("Settings")
            .sheet(item: $editorTarget, onDismiss: reloadStations) { target in
                StationEditorView(station: target.station)
            }
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await wallet.load()
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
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

    private var walletConnected: Bool {
        if case .connected = wallet.state { return true }
        return false
    }

    private func reloadValues() {
        streamQuality = StreamQualitySetting().quality
        autoBoostOn = BoostSettings().isEnabled
    }
}

private struct DiagnosticsSettingsView: View {
    var body: some View {
        List {
            NavigationLink("Playback log") { PlaybackLogView() }
                .accessibilityIdentifier("playbackLogLink")
        }
        .navigationTitle("Diagnostics")
        .navigationBarTitleDisplayMode(.inline)
    }
}
#endif
