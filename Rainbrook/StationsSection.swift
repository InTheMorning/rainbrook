#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// ADR 0040 items 6 to 11: station playback, editing and Undo in Live.
@MainActor
struct StationsSection: View {
    private struct EditorTarget: Identifiable {
        let id = UUID()
        let station: Station?
    }

    let player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    @Binding var pending: StationDeletion?
    @State private var stations = StationStore().stations
    @State private var selectedID = StationStore().selectedID
    @State private var editorTarget: EditorTarget?

    var body: some View {
        Section {
            if stations.isEmpty && pending == nil {
                Text("Add a station to play.")
                    .foregroundStyle(.secondary)
            }
            ForEach(StationList.rows(stations: stations, pending: pending)) { row in
                switch row {
                case .station(let station):
                    stationRow(station)
                        .swipeActions {
                            Button("Delete Station", role: .destructive) {
                                // ADR 0040 item 64: the tap gesture of the list removes the message. Delete in the
                                // next turn of the main actor, so that this tap does not remove the new message.
                                Task { @MainActor in delete(station) }
                            }
                        }
                case .deleted(let deletion):
                    HStack {
                        Text(deletion.message)
                        Spacer()
                        Button("Undo") {
                            StationStore().restore(deletion)
                            pending = nil
                            reloadStations()
                            trackInfo.reloadSettings()
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            Button("Add Station") { openEditor(nil) }
                .disabled(stations.count >= StationStore.maximumCount)
                .accessibilityIdentifier("addStation")
        } header: {
            Text("Stations")
        } footer: {
            VStack(alignment: .leading) {
                Text("A tap on a station plays it. The info button edits it.")
                if let relayMessage = RelayStatusText.message(for: trackInfo.relayStatus) {
                    Text(relayMessage)
                        .accessibilityIdentifier("trackInfoStatus")
                }
            }
        }
        .onAppear(perform: reloadStations)
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
            reloadStations()
        }
        .sheet(item: $editorTarget, onDismiss: {
            reloadStations()
            trackInfo.reloadSettings()
        }) { target in
            StationEditorView(station: target.station) {
                if let station = target.station { delete(station) }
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
                openEditor(station)
            } label: {
                Label("Edit \(station.name)", systemImage: "info.circle")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
        }
    }

    private func openEditor(_ station: Station?) {
        pending = nil
        editorTarget = EditorTarget(station: station)
    }

    private func play(_ station: Station) {
        pending = nil
        StationStore().select(id: station.id)
        reloadStations()
        player.playStationFromControls()
        trackInfo.reloadSettings()
    }

    private func delete(_ station: Station) {
        guard let deletion = StationStore().deleteForUndo(id: station.id) else { return }
        if deletion.wasSelected { player.stop() }
        pending = deletion
        reloadStations()
        trackInfo.reloadSettings()
        // ADR 0040 item 65: VoiceOver reads the delete message.
        AccessibilityNotification.Announcement(deletion.message).post()
    }

    private func reloadStations() {
        let store = StationStore()
        stations = store.stations
        selectedID = store.selectedID
    }
}
#endif
