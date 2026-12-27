#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The station that the editor opens for, or nil for a new station.
struct StationEditorTarget: Identifiable {
    let id = UUID()
    let station: StationRow?
}

/// ADR 0058 items 6 to 11: station playback, editing and Undo in Live.
/// The list view applies `stationEditorSheet`. A sheet in a list row closes when the list rebuilds its rows,
/// for example when the follows load after the start of the app.
@MainActor
struct StationsSection: View {
    let player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Binding var editorTarget: StationEditorTarget?
    private let stations = StationsModel.shared
    private var report = ContentReport()
    @EnvironmentObject private var follows: FollowsModel

    var body: some View {
        Section {
            if stations.view.rows.isEmpty {
                Text("Add a station to play.")
                    .foregroundStyle(.secondary)
            }
            ForEach(stations.view.rows, id: \.id) { station in
                stationRow(station)
                    .earlyCoverRow(station.id, section: "stations")
                    .swipeActions {
                        Button("Delete Station", role: .destructive) { delete(station) }
                    }
            }
            Button("Add Station") { openEditor(nil) }
                .disabled(stations.view.isFull)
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
        .contentReportSheet(report)
        .task(id: follows.indexBase) { await stations.open() }
        // ADR 0053, energy audit item D1: the feed reads of the list end when the list goes.
        .onDisappear { stations.leaveList() }
    }

    private func stationRow(_ station: StationRow) -> some View {
        let isSelected = station.id == stations.view.selected
        return HStack {
            Button {
                play(station)
            } label: {
                HStack {
                    if case .feed = station.kind {
                        BrowserArtwork(cover: Cover(station.imageUrl, source: .index),
                                       color: ColorTokens.feed)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(station.name)
                            .foregroundStyle(.primary)
                        switch station.kind {
                        case .feed:
                            Text("From a feed")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        case .typed:
                            if let stream = station.stream {
                                Text(stream)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }
                        if station.showsLiveDot { LiveDot() }
                        if station.state == .offAir {
                            Text("Off air").foregroundStyle(.secondary)
                        }
                        if case .failed(let text) = station.state {
                            Text(text).foregroundStyle(.secondary)
                        }
                    }
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark")
                            .foregroundStyle(.tint)
                            .accessibilityHidden(true)
                    }
                    if station.canPlay { LivePlayGlyph() }
                }
                .contentShape(Rectangle())
            }
            .disabled(!station.canPlay)
            .buttonStyle(.plain)
            .accessibilityAddTraits(isSelected ? .isSelected : [])
            if station.kind == .typed {
                Button { openEditor(station) } label: {
                    Label(appText("Edit %@", station.name), systemImage: "ellipsis")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
            } else if case .feed(let group, let feedGuid) = station.kind {
                LiveBellButton(feedGuid: feedGuid, title: station.name, group: group)
                Menu {
                    Button("Delete Station", role: .destructive) { delete(station) }
                    if let subject = ReportSubject.station(station) {
                        Button { report.open(subject) } label: { ReportMenuLabel() }
                    }
                } label: {
                    Label("More", systemImage: "ellipsis").labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .menuOrder(.fixed)
            }
        }
    }

    private func openEditor(_ station: StationRow?) {
        editorTarget = StationEditorTarget(station: station)
    }

    private func play(_ station: StationRow) {
        Task {
            await stations.send(.select(id: station.id))
            player.playStationFromControls()
        }
    }

    private func delete(_ station: StationRow) {
        Self.delete(station, player: player, trackInfo: trackInfo, undoCenter: undoCenter)
    }

    static func delete(
        _ station: StationRow, player: RadioPlayer, trackInfo: TrackInfoModel, undoCenter: UndoCenter
    ) {
        Task {
            guard let deletion = await StationsModel.shared.send(.delete(id: station.id))?.deletion else { return }
            if deletion.wasSelected { player.stop() }
            undoCenter.removed(Removal(item: .station, title: station.name, count: 1), undo: .station(deletion))
            trackInfo.reloadSettings()
        }
    }
}

extension View {
    /// Shows the station editor of `StationsSection`. Apply it to the list, not to a row or a section.
    @MainActor
    func stationEditorSheet(
        target: Binding<StationEditorTarget?>, player: RadioPlayer, trackInfo: TrackInfoModel,
        undoCenter: UndoCenter
    ) -> some View {
        sheet(item: target, onDismiss: { trackInfo.reloadSettings() }) { target in
            StationEditorView(station: target.station) {
                if let station = target.station {
                    StationsSection.delete(station, player: player, trackInfo: trackInfo, undoCenter: undoCenter)
                }
            }
        }
    }
}
#endif
