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
                    LiveCatalogSections(view: follows.liveTab.music, player: player)
                case .podcasts:
                    LiveCatalogSections(view: follows.liveTab.podcasts, player: player)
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
            let width = LiveStationAddRow.iconRowArtwork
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
            Text(line).foregroundStyle(.textMuted)
        }
        if LiveTab.needsFollow(follows.list) {
            Text("Follow an artist in Search to see their live items here.")
        } else {
            if case .failed(let text, _) = follows.liveTab.state {
                Text(text).foregroundStyle(.textMuted)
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

    var body: some View {
        if let line = FilterStateText.line(view.filter) {
            Text(line).foregroundStyle(.textMuted)
        }
        if case .failed(let text, _) = view.state {
            Text(text).foregroundStyle(.textMuted)
        }
        // musicindex ADR 0140 R-LIVETAB-1 item 4: after a 404 of the group podcast, the note replaces the rows.
        if let note = view.note {
            Text(note).foregroundStyle(.textMuted)
        } else {
            LiveItemsSection(title: appText("Live now"), rows: view.liveNow, player: player, controls: .icons)
            LiveItemsSection(title: appText("Starting soon"), rows: view.startingSoon, player: player, controls: .icons, earlySection: "soon")
            if LiveTabModel.showsEmptyText(view) {
                Text("Nothing is live or starting soon.").foregroundStyle(.textMuted)
            }
        }
    }
}

/// The controls of a live row.
enum LiveRowControls {
    /// A row with playback as its only action.
    case playOnly
    /// The icons of **Music** and **Podcasts** (musicindex ADR 0140 R-LIVETAB-5).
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
            Section(mutedTitle: title) {
                ForEach(rows) { row in
                    Group {
                        if controls == .playOnly {
                            LiveItemPlaybackRow(row: row, player: player)
                        } else {
                            LiveStationAddRow(row: row, player: player)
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
    @State private var error: String?
    @State private var adding = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openBrowserRoute) private var openRoute
    @ScaledMetric(relativeTo: .body) private var glyphSize = 20.0

    var body: some View {
        VStack(alignment: .leading) {
            iconRow
            if let error {
                Text(error).foregroundStyle(Color.danger)
            }
        }
    }

    /// A tap outside the controls and the feed link plays the live item.
    private var iconRow: some View {
        HStack(alignment: .top, spacing: 12) {
            BrowserArtwork(cover: Cover(row.imageUrl, source: .index), color: ColorTokens.feed, size: Self.iconRowArtwork)
            VStack(alignment: .leading, spacing: 4) {
                let lines = LiveRowLines(row.lines)
                // The row does not repeat its title (musicindex ADR 0180 R-ROWTEXT-2 item 5), so the title is the link.
                let titleIsLink = lines.name == nil && row.feedTitle != nil
                ExplicitTitle(title: Text(row.title).fontWeight(.medium).foregroundStyle(titleIsLink ? Color.accentColor : .primary),
                              isExplicit: row.isExplicit)
                    .modifier(LiveTitleLink(open: titleIsLink ? { openFeed(title: row.title) } : nil))
                if let name = lines.name { feedLink(name) }
                let layout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
                layout {
                    LiveRowTime(part: lines.time).layoutPriority(1)
                    icons.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if row.canPlay { player.playLiveItem(row) }
        }
    }

    private func openFeed(title: String) {
        openRoute(.feed(feedGuid: row.feedGuid, title: title, group: row.group))
    }

    private func feedLink(_ title: String) -> some View {
        Button { openFeed(title: title) } label: {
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
            if row.canPlay {
                RoundLiveButton(control: .play, title: row.title) { player.playLiveItem(row) }
            }
            bell
            // **Added** stays a button with no action, so a tap on it does not play the row.
            Button { if !row.added { add() } } label: {
                Image(systemName: row.added ? "checkmark" : "plus")
                    .font(.system(size: glyphSize))
                    .foregroundStyle(row.added ? Color.accentColor : Color.textMuted)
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
        if row.canPlay && row.section == .liveNow {
            HStack(spacing: 12) {
                rowButton
                    .accessibilityRepresentation {
                        LiveItemLabel(row: row).accessibilityElement(children: .combine)
                    }
                RoundLiveButton(control: .play, title: row.title, action: play)
            }
        } else if row.canPlay {
            rowButton.accessibilityHint("Play")
        } else {
            LiveItemLabel(row: row)
        }
    }

    private var rowButton: some View {
        Button(action: play) { LiveItemLabel(row: row) }
            .buttonStyle(.plain)
    }

    private func play() { player.playLiveItem(row) }
}

struct LiveItemLabel: View {
    let row: LiveTabRow

    var body: some View {
        HStack(spacing: 12) {
            BrowserArtwork(cover: Cover(row.imageUrl, source: .index), color: ColorTokens.feed)
            VStack(alignment: .leading, spacing: 4) {
                ExplicitTitle(title: Text(row.title).foregroundStyle(.primary), isExplicit: row.isExplicit)
                let lines = LiveRowLines(row.lines)
                if let name = lines.name {
                    Text(name).font(.subheadline).foregroundStyle(.textMuted)
                }
                LiveRowTime(part: lines.time)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: ItemRow.height)
        .contentShape(Rectangle())
    }
}

/// The title of a live item that has the name of its feed opens the feed page.
private struct LiveTitleLink: ViewModifier {
    let open: (() -> Void)?

    func body(content: Content) -> some View {
        if let open {
            Button(action: open) {
                HStack(spacing: 6) {
                    content.multilineTextAlignment(.leading)
                    Image(systemName: "chevron.forward").font(.subheadline).imageScale(.small)
                        .foregroundStyle(Color.accentColor).accessibilityHidden(true)
                }
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .padding(.vertical, -12)
            .accessibilityRemoveTraits(.isButton)
            .accessibilityAddTraits(.isLink)
        } else {
            content
        }
    }
}

private struct LiveRowLines {
    let name: String?
    let time: RowLineText.Part?

    init(_ lines: [RowLine]) {
        let parts = lines.flatMap { RowLineText($0).parts }
        name = parts.first { $0.style == .plain }?.visible
        time = parts.first {
            switch $0.style {
            case .liveNow, .startTime: true
            default: false
            }
        }
    }
}

/// **Live now** with the live dot, or the start time of an upcoming row.
private struct LiveRowTime: View {
    let part: RowLineText.Part?

    var body: some View {
        if let part {
            switch part.style {
            case .liveNow:
                LiveDot(text: part.visible).font(.caption)
            case .startTime(let start):
                TimelineView(.everyMinute) { context in
                    Text(startTimeText(start: liveStartTime(start: start, now: context.date), language: appLanguage))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .fixedSize(horizontal: false, vertical: true)
            default:
                EmptyView()
            }
        }
    }
}
#endif
