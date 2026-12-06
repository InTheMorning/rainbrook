#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// The station that the editor opens for, or nil for a new station.
struct StationEditorTarget: Identifiable {
    let id = UUID()
    let station: Station?
}

/// ADR 0040 items 6 to 11: station playback, editing and Undo in Live.
/// The list view applies `stationEditorSheet`. A sheet in a list row closes when the list rebuilds its rows,
/// for example when the follows load after the start of the app.
@MainActor
struct StationsSection: View {
    let player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    @Binding var pending: StationDeletion?
    @Binding var editorTarget: StationEditorTarget?
    @State private var stations = StationStore().stations
    @State private var selectedID = StationStore().selectedID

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
                    ActionMessageRow(text: deletion.message) {
                        StationStore().restore(deletion)
                        pending = nil
                        reloadStations()
                        trackInfo.reloadSettings()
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
                Text("A tap on a station plays it. The more button edits it.")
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
                Label("Edit \(station.name)", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
        }
    }

    private func openEditor(_ station: Station?) {
        pending = nil
        editorTarget = StationEditorTarget(station: station)
    }

    private func play(_ station: Station) {
        pending = nil
        StationStore().select(id: station.id)
        reloadStations()
        player.playStationFromControls()
        trackInfo.reloadSettings()
    }

    private func delete(_ station: Station) {
        StationsSection.delete(station, player: player, trackInfo: trackInfo, pending: $pending)
        reloadStations()
    }

    /// Deletes the station with Undo. The section reloads its rows from the `UserDefaults` notification.
    static func delete(
        _ station: Station, player: RadioPlayer, trackInfo: TrackInfoModel, pending: Binding<StationDeletion?>
    ) {
        guard let deletion = StationStore().deleteForUndo(id: station.id) else { return }
        if deletion.wasSelected { player.stop() }
        pending.wrappedValue = deletion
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

extension View {
    /// Shows the station editor of `StationsSection`. Apply it to the list, not to a row or a section.
    @MainActor
    func stationEditorSheet(
        target: Binding<StationEditorTarget?>, player: RadioPlayer, trackInfo: TrackInfoModel,
        pending: Binding<StationDeletion?>
    ) -> some View {
        sheet(item: target, onDismiss: { trackInfo.reloadSettings() }) { target in
            StationEditorView(station: target.station) {
                if let station = target.station {
                    StationsSection.delete(station, player: player, trackInfo: trackInfo, pending: pending)
                }
            }
        }
    }
}
#endif
