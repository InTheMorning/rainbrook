#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

@MainActor
struct LiveView: View {
    let player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @State private var stationEditorTarget: StationEditorTarget?
    @EnvironmentObject private var follows: FollowsModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            SegmentedControl(
                selection: Binding<LiveSegment>(get: { follows.liveTab.segment }, set: { segment in
                    _ = Task<Void, Never> { await follows.live.select(segment) }
                }),
                segments: follows.liveTab.segments.map { ($0, segmentTitle($0)) }
            )
            .padding(.horizontal)
            List {
                switch follows.liveTab.segment {
                case .myStations:
                    StationsSection(player: player, trackInfo: trackInfo, editorTarget: $stationEditorTarget)
                    followedSections
                case .music:
                    LiveCatalogSections(view: follows.liveTab.music, player: player, controls: .words)
                case .podcasts:
                    LiveCatalogSections(view: follows.liveTab.podcasts, player: player, controls: .icons)
                }
            }
            .earlyCoverList(earlyRows)
        }
        .libraryRowActions(player: player)
        .stationEditorSheet(
            target: $stationEditorTarget, player: player, trackInfo: trackInfo, undoCenter: undoCenter
        )
        .task(id: follows.indexBase) {
            await follows.runLive { view in
                player.updateLiveItemStatus(view.liveNow + view.music.liveNow + view.podcasts.liveNow)
            }
        }
        // musicindex ADR 0140 R-STATION-2: the station list reads its feeds only while it shows. The page sends the two
        // events, so a row that scrolls out of view cannot end the reads.
        .task(id: stationListTask) {
            if stationListTask.shows { await StationsModel.shared.open() } else { StationsModel.shared.leaveList() }
        }
        .onDisappear { StationsModel.shared.leaveList() }
        .task(id: StationsModel.shared.view.feedGuids) { await follows.refreshLiveStations() }
        .task(id: follows.list) { await follows.readFollowedFeeds() }
        .task(id: SavedCatalogFilter.shared.filter) { await follows.readFollowedFeeds() }
        .onDisappear { Task { await follows.liveRunner.send(.closed) } }
        .onChange(of: scenePhase, initial: true) { oldPhase, newPhase in
            Task {
                if newPhase == .active {
                    await follows.liveRunner.send(.appResumed(nowMs: SearchListRunner.nowMs(),
                                                              unixSecs: Int64(Date().timeIntervalSince1970)))
                } else if oldPhase == .active { await follows.liveRunner.send(.appPaused) }
            }
        }
    }

    private struct StationListTask: Equatable {
        let base: URL
        let shows: Bool
    }

    private var stationListTask: StationListTask {
        StationListTask(base: follows.indexBase, shows: follows.liveTab.segment == .myStations && scenePhase == .active)
    }

    private var earlyRows: [EarlyCoverRow] {
        let live = follows.liveTab
        switch live.segment {
        case .myStations:
            let stations = EarlyCoverRow.rows(StationsModel.shared.view.rows, id: \.id, section: "stations",
                                              width: StationsSection.artwork) {
                $0.kind == .typed ? nil : Cover($0.imageUrl, source: .index)
            }
            guard !LiveTab.needsFollow(follows.list) else { return stations }
            return stations + LiveItemsSection.earlyRows(live.liveNow, section: "live")
                + LiveItemsSection.earlyRows(live.startingSoon, section: "soon")
                + LiveItemsSection.earlyRows(live.recentlyLive, section: "recent")
        case .music, .podcasts:
            let catalog = live.segment == .music ? live.music : live.podcasts
            guard catalog.note == nil else { return [] }
            let width = live.segment == .podcasts ? LiveStationAddRow.iconRowArtwork : 44
            return LiveItemsSection.earlyRows(catalog.liveNow, section: "live", width: width)
                + LiveItemsSection.earlyRows(catalog.startingSoon, section: "soon", width: width)
        }
    }

    private func segmentTitle(_ segment: LiveSegment) -> String {
        switch segment {
        case .myStations: appText("My Stations")
        case .music: appText("Music")
        case .podcasts: appText("Podcasts")
        }
    }

    @ViewBuilder
    private var followedSections: some View {
        if let line = FilterStateText.line(follows.liveTab.filter) {
            Text(line).foregroundStyle(.secondary)
        }
        if LiveTab.needsFollow(follows.list) {
            Text("Follow an artist in Search to see their live items here.")
        } else {
            if case .failed(let text) = follows.liveTab.state {
                Text(text).foregroundStyle(.secondary)
            }
            LiveItemsSection(title: appText("Live now"), rows: follows.liveTab.liveNow, player: player)
            LiveItemsSection(title: appText("Starting soon"), rows: follows.liveTab.startingSoon, player: player, earlySection: "soon")
            LiveItemsSection(title: appText("Recently live"), rows: follows.liveTab.recentlyLive, player: player, earlySection: "recent")
        }
    }
}

@MainActor
private struct LiveCatalogSections: View {
    let view: LiveSegmentView
    let player: RadioPlayer
    let controls: LiveRowControls

    var body: some View {
        if let line = FilterStateText.line(view.filter) {
            Text(line).foregroundStyle(.secondary)
        }
        if case .failed(let text) = view.state {
            Text(text).foregroundStyle(.secondary)
        }
        // musicindex ADR 0140 R-LIVETAB-1 item 4: after a 404 of the group podcast, the note replaces the rows.
        if let note = view.note {
            Text(note).foregroundStyle(.secondary)
        } else {
            LiveItemsSection(title: appText("Live now"), rows: view.liveNow, player: player, controls: controls)
            LiveItemsSection(title: appText("Starting soon"), rows: view.startingSoon, player: player, controls: controls, earlySection: "soon")
            if LiveTabModel.showsEmptyText(view) {
                Text("Nothing is live or starting soon.").foregroundStyle(.secondary)
            }
        }
    }
}

/// The controls of a live row. musicindex ADR 0140 R-LIVETAB-5 gives the icons to **Podcasts** only.
enum LiveRowControls {
    /// The row plays, and it has no bell and no **Add**.
    case playOnly
    case words
    case icons
}

@MainActor
struct LiveItemsSection: View {
    let title: String
    let rows: [LiveTabRow]
    let player: RadioPlayer
    var controls = LiveRowControls.playOnly
    var earlySection = "live"

    static func earlyRows(_ rows: [LiveTabRow], section: String, width: CGFloat = 44) -> [EarlyCoverRow] {
        EarlyCoverRow.rows(rows, id: \.id, section: section, width: width) { Cover($0.imageUrl, source: .index) }
    }

    var body: some View {
        if !rows.isEmpty {
            Section(title) {
                ForEach(rows) { row in
                    Group {
                        if controls == .playOnly {
                            LiveItemPlaybackRow(row: row, player: player)
                        } else {
                            LiveStationAddRow(row: row, player: player, showsIcons: controls == .icons)
                        }
                    }
                    .earlyCoverRow(row.id, section: earlySection)
                }
            }
        }
    }
}

@MainActor
private struct LiveStationAddRow: View {
    /// The artwork of a row with icons, in points.
    static let iconRowArtwork: CGFloat = 56

    let row: LiveTabRow
    let player: RadioPlayer
    let showsIcons: Bool
    @State private var error: String?
    @State private var adding = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openBrowserRoute) private var openRoute
    @ScaledMetric(relativeTo: .body) private var glyphSize = 20.0
    @ScaledMetric(relativeTo: .body) private var playSize = 32.0

    var body: some View {
        VStack(alignment: .leading) {
            if showsIcons { iconRow } else { wordRow }
            if let error {
                Text(error).foregroundStyle(Color.danger)
            }
        }
    }

    private var wordRow: some View {
        // At an accessibility text size, the controls are below the text. Else they break its words.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .trailing, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            LiveItemPlaybackRow(row: row, player: player)
            // The bell target and the padding of Add give the space.
            HStack(spacing: 0) {
                bell
                Button(action: add) {
                    if row.added { Text("Added") } else { Text("Add") }
                }
                .buttonStyle(.borderless)
                .disabled(row.added || adding)
                .padding(.leading, 8)
            }
        }
    }

    /// musicindex ADR 0140 R-LIVETAB-5. A tap outside the controls and the show name plays, as in the other rows.
    private var iconRow: some View {
        HStack(alignment: .top, spacing: 12) {
            BrowserArtwork(cover: Cover(row.imageUrl, source: .index), color: ColorTokens.feed, size: Self.iconRowArtwork)
            VStack(alignment: .leading, spacing: 4) {
                ExplicitTitle(title: Text(row.title).fontWeight(.medium).foregroundStyle(.primary), isExplicit: row.isExplicit)
                if let feedTitle = row.feedTitle { showLink(feedTitle) }
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
                layout {
                    LiveRowTime(row: row).layoutPriority(1)
                    icons.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if row.showsPlay { player.playLiveItem(row) }
        }
    }

    private func showLink(_ title: String) -> some View {
        Button { openRoute(.feed(feedGuid: row.feedGuid, title: title, group: row.group)) } label: {
            HStack(spacing: 6) {
                Text(title).multilineTextAlignment(.leading)
                Image(systemName: "chevron.forward").imageScale(.small).accessibilityHidden(true)
            }
            .font(.subheadline)
            .foregroundStyle(Color.accentColor)
            // The target is at least 44 points high, and the text lines keep their distance.
            .padding(.vertical, 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .padding(.vertical, -14)
        .accessibilityRemoveTraits(.isButton)
        .accessibilityAddTraits(.isLink)
    }

    private var icons: some View {
        // At an accessibility text size, the glyphs fill their targets.
        HStack(spacing: dynamicTypeSize.isAccessibilitySize ? 8 : 0) {
            if row.showsPlay {
                Button { player.playLiveItem(row) } label: {
                    Image(systemName: "play.fill")
                        .font(.system(size: playSize * 0.45))
                        .foregroundStyle(Color.onAccent)
                        .frame(width: playSize, height: playSize)
                        .background(Color.accentColor, in: Circle())
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(spokenName(appText("Play"), row.title))
            }
            bell
            // **Added** stays a button with no action, so a tap on it does not play the row.
            Button { if !row.added { add() } } label: {
                Image(systemName: row.added ? "checkmark" : "plus")
                    .font(.system(size: glyphSize))
                    .foregroundStyle(row.added ? Color.accentColor : Color.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(spokenName(row.added ? appText("Added") : appText("Add"), row.feedTitle ?? row.title))
            .accessibilityRemoveTraits(row.added ? .isButton : [])
        }
        // The glyph, not its target, is at the right edge of the text column.
        .padding(.trailing, -max(0, (44 - glyphSize) / 2))
    }

    private var bell: some View {
        LiveBellButton(feedGuid: row.feedGuid, title: row.feedTitle ?? row.title, group: row.group)
    }

    private func spokenName(_ control: String, _ title: String) -> Text {
        Text(verbatim: "\(control), \(title)")
    }

    private func add() {
        guard !adding else { return }
        adding = true
        error = nil
        Task {
            defer { adding = false }
            let result = await StationsModel.shared.send(.addFeed(
                id: UUID().uuidString, feedGuid: row.feedGuid, group: row.group,
                liveItemGuid: row.id, title: row.feedTitle ?? row.title, imageUrl: row.imageUrl
            ))
            if let failure = result?.error {
                error = stationErrorText(error: failure, language: appLanguage)
            }
        }
    }
}

@MainActor
struct LiveItemPlaybackRow: View {
    let row: LiveTabRow
    let player: RadioPlayer

    var body: some View {
        if row.showsPlay {
            Button { player.playLiveItem(row) } label: {
                LiveItemLabel(row: row)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Play")
        } else {
            LiveItemLabel(row: row)
        }
    }
}

struct LiveItemLabel: View {
    let row: LiveTabRow

    var body: some View {
        HStack(spacing: 12) {
            BrowserArtwork(cover: Cover(row.imageUrl, source: .index), color: ColorTokens.feed)
            VStack(alignment: .leading, spacing: 4) {
                ExplicitTitle(title: Text(row.title).foregroundStyle(.primary), isExplicit: row.isExplicit)
                if let feedTitle = row.feedTitle {
                    Text(feedTitle).font(.subheadline).foregroundStyle(.secondary)
                }
                LiveRowTime(row: row)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if row.showsPlay {
                LivePlayGlyph()
            }
        }
        .frame(minHeight: ItemRow.height)
        .contentShape(Rectangle())
    }
}

/// **Live now** with the live dot, or the start time of an upcoming row.
private struct LiveRowTime: View {
    let row: LiveTabRow

    var body: some View {
        if row.showsLiveDot {
            LiveDot().font(.caption)
        } else if row.section == .startingSoon, let start = row.scheduledStart {
            TimelineView(.everyMinute) { context in
                Text(startTimeText(start: liveStartTime(start: start, now: context.date), language: appLanguage))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
        }
    }
}

private extension LiveTabRow {
    var showsPlay: Bool { canPlay && section != .startingSoon }
}

struct LivePlayGlyph: View {
    var body: some View {
        Image(systemName: "play.fill")
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}
#endif
