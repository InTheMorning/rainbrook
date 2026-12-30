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
    @Environment(\.openBrowserRoute) private var openRoute
    @ScaledMetric(relativeTo: .body) private var glyphSize = 20.0
    @State private var playingID: String?

    /// The cover of a station row, in points.
    static let artwork: CGFloat = 56

    var body: some View {
        Section {
            if stations.view.rows.isEmpty {
                Text("Add a station to play.")
                    .foregroundStyle(.textMuted)
            }
            ForEach(stations.view.rows, id: \.id) { station in
                stationRow(station)
                    .earlyCoverRow(station.id, section: "stations")
                    .swipeActions {
                        Button("Delete Station", role: .destructive) { delete(station) }
                    }
            }
        } header: {
            HStack {
                Text("Stations").foregroundStyle(.textMuted)
                Spacer()
                Button { openEditor(nil) } label: {
                    Label("Add Station", systemImage: "plus")
                        .labelStyle(.iconOnly)
                        .font(.system(size: glyphSize))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .disabled(stations.view.isFull)
                .accessibilityIdentifier("addStation")
                // The glyph is above the more buttons of the rows, and the target does not make the header higher.
                .padding(.vertical, -12)
            }
        } footer: {
            if let relayMessage = RelayStatusText.message(for: trackInfo.relayStatus) {
                Text(relayMessage).foregroundStyle(.textMuted)
                    .accessibilityIdentifier("trackInfoStatus")
            }
        }
        .onReceive(player.playingStation) { playingID = $0 }
        .contentReportSheet(report)
    }

    /// musicindex ADR 0140 R-STATION-5. The more button is the only control of the row, and a tap on the row plays.
    private func stationRow(_ station: StationRow) -> some View {
        HStack(spacing: 0) {
            if station.canPlay {
                Button { play(station) } label: { stationLabel(station) }.buttonStyle(.plain)
            } else {
                stationLabel(station).accessibilityElement(children: .combine)
            }
            switch station.kind {
            case .typed:
                Button { openEditor(station) } label: { moreGlyph(Text(verbatim: appText("Edit %@", station.name))) }
                    .buttonStyle(.borderless)
            case .feed(let group, let feedGuid):
                Menu {
                    Group {
                        // The label for a station of the group music is an open point of musicindex ADR 0140.
                        if group == .podcast {
                            Button { openRoute(.feed(feedGuid: feedGuid, title: station.name, group: group)) } label: {
                                Label("Go to Show", systemImage: "chevron.forward")
                            }
                        }
                        Button(role: .destructive) { delete(station) } label: {
                            ActionLabel(appText("Delete Station"), glyph: RemovalAction.deleteStation.glyph)
                        }
                        if let subject = ReportSubject.station(station) {
                            Button { report.open(subject) } label: { ReportMenuLabel() }
                        }
                    }
                    // musicindex ADR 0154 R-SLIDEICON-2 item 2: a glyph has the text color of the menu.
                    .tint(.primary)
                } label: {
                    moreGlyph(Text("More"))
                }
                .buttonStyle(.borderless)
                .menuOrder(.fixed)
            }
        }
    }

    private func stationLabel(_ station: StationRow) -> some View {
        let isPlaying = station.id == playingID
        let isOffAir = !isPlaying && station.rowState == .offAir
        return HStack(spacing: 12) {
            if station.kind == .typed {
                TypedStationArtwork(size: Self.artwork)
            } else {
                BrowserArtwork(cover: Cover(station.imageUrl, source: .index), color: ColorTokens.feed, size: Self.artwork)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    // The second line says that the station plays.
                    if isPlaying { NowPlayingBars().accessibilityHidden(true) }
                    Text(station.name).fontWeight(.medium)
                }
                .foregroundStyle(isPlaying ? Color.accentColor : isOffAir ? Color.textMuted : Color.primary)
                Group {
                    if isPlaying { Text("Playing") } else { stationState(station) }
                }
                .font(.subheadline)
                .foregroundStyle(Color.textMuted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
    }

    /// The state line of a station that does not play. Before the first answer of its feed, the row has no line.
    @ViewBuilder
    private func stationState(_ station: StationRow) -> some View {
        switch station.rowState {
        case .liveNow:
            LiveDot()
        case .next(let start):
            TimelineView(.everyMinute) { context in
                Text(stationNextText(start: liveStartTime(start: start, now: context.date), language: appLanguage))
            }
        case .stream:
            Text(stationStreamText(language: appLanguage))
        case .offAir:
            Text("Off air")
        case nil:
            EmptyView()
        }
    }

    private func moreGlyph(_ name: Text) -> some View {
        Label { name } icon: { Image(systemName: "ellipsis") }
            .labelStyle(.iconOnly)
            .font(.system(size: glyphSize))
            .foregroundStyle(Color.textMuted)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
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

/// The placeholder cover of a typed station (musicindex ADR 0140 R-STATION-5 item 2).
private struct TypedStationArtwork: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: "dot.radiowaves.left.and.right")
            .font(.system(size: size * 0.4))
            .foregroundStyle(Color.textMuted)
            .frame(width: size, height: size)
            .background(Color.accentColor.opacity(0.15))
            .artCorners()
            .accessibilityHidden(true)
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
