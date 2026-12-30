#if os(iOS)
import AVKit
import MusicIndexFFI
import SwiftUI
import RainbrookCore

@MainActor
struct PlayerView: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    @ObservedObject var player: RadioPlayer
    @ObservedObject private var progress: PlaybackProgress
    @ObservedObject var trackInfo: TrackInfoModel
    /// Opens the page of the title of the top bar.
    private let openPage: (PlayerPage) -> Void
    /// ADR 0054 §The station list: Play is active only with a selected station.
    private var selectedStation: StationRow? { StationsModel.shared.selected }
    /// musicindex ADR 0176 R-SEEKZOOM-1: the touch on the seek bar and the lens.
    @State private var seekPress = SeekPressModel()
    @State private var moodbar = MoodbarModel()
    @AppStorage(SeekBarLook.key) private var seekBarLook = SeekBarLook.initial
    @State private var showingQueue = false
    @State private var showingSongs = false
    @State private var editedStation: StationEditorTarget?
    @State private var manualSheet: BoostModel.ManualSheet?
    @State private var showingWallet = false
    @State private var fullScreen = VideoFullScreen()
    /// Stays true until the full screen is closed, so the cover square takes the picture only after it.
    @State private var fullScreenHasPicture = false
    /// The lines of the text space that a station and a live item keep: title, artist and source.
    @ScaledMetric(relativeTo: .title2) private var titleLine = 28.0
    @ScaledMetric(relativeTo: .title3) private var artistLine = 25.0
    @ScaledMetric(relativeTo: .footnote) private var sourceLine = 18.0
    @ScaledMetric(relativeTo: .subheadline) private var albumLine = 20.0
    private let textSpacing = 2.0
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(player: RadioPlayer, trackInfo: TrackInfoModel, openPage: @escaping (PlayerPage) -> Void) {
        self.player = player
        self.progress = player.progress
        self.trackInfo = trackInfo
        self.openPage = openPage
    }

    /// A UI test opens the queue screen with no current item.
    private var showsEmptyQueue: Bool {
        #if DEBUG
        UITestQueueState.requested != nil
        #else
        false
        #endif
    }

    private var sourceName: SourceName {
        MusicIndexFFI.sourceName(
            liveItem: player.liveItem,
            queueContextTitle: player.transport.isOnDemand ? QueueContextTitle.shown(player.queueView.contextTitle) : nil,
            stationName: selectedStation?.name, appName: StationLines.unknownTitle,
            queueContextPage: player.queueView.contextPage, station: selectedStation?.kind
        )
    }

    private var playingStation: StationRow? {
        guard BoostShowState.stationPlays(
            transportIsTrack: player.transport.isOnDemand, liveItemPlays: player.liveItem != nil, state: player.state
        ) else { return nil }
        return selectedStation
    }

    private var isAtLiveOffset: Bool {
        guard transportHasWindow(source: player.transport), let window = player.window,
              let position = player.position, position.isFinite else { return false }
        return window.distanceBehind(position: position) <= window.effectiveOffset()
    }

    var body: some View {
        NavigationStack {
            Group {
                if verticalSizeClass == .compact {
                    HStack(spacing: 32) {
                        cover
                            .layoutPriority(1)
                        controls
                    }
                } else {
                    VStack(spacing: 4) {
                        cover
                            .layoutPriority(1)
                        controls
                    }
                }
            }
            // R-VIDEO-4 items 3 and 4: the small vertical spaces let the cover use the full content width.
            .padding(.horizontal, PlayerLayout.screenMargin)
            .padding(.vertical, 4)
            .undoPill(priority: 1)
            .libraryRowActions(player: player)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(sourceName.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    PlayerBarTitle(source: sourceName, open: openPage)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.down")
                    }
                    .accessibilityLabel("Close the player")
                }
                if player.queueView.current != nil || showsEmptyQueue {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showingQueue = true } label: {
                            Label("Queue", systemImage: "list.bullet")
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityIdentifier("queueButton")
                    }
                }
            }
            .sheet(isPresented: $showingQueue) {
                QueueView(player: player, albumTitle: trackInfo.albumText)
            }
            .sheet(isPresented: $showingSongs) {
                EpisodeSongSheet(player: player)
            }
            .fullScreenCover(isPresented: Binding(get: { fullScreen.isOpen }, set: { if !$0 { handleFullScreen(.close) } }),
                             onDismiss: { fullScreenHasPicture = false }) {
                FullScreenVideo(player: player, progress: player.progress, onTurn: turn)
            }
            .onChange(of: player.hasPicture) { _, hasPicture in
                if !hasPicture { handleFullScreen(.pictureEnded) }
            }
            .onAppear { handleFullScreen(.appear(isLandscape: verticalSizeClass == .compact)) }
            .onChange(of: verticalSizeClass) { _, sizeClass in turn(isLandscape: sizeClass == .compact) }
            .sheet(item: $editedStation, onDismiss: {
                trackInfo.reloadSettings()
            }) { target in
                StationEditorView(station: target.station) {
                    if let station = target.station {
                        StationsSection.delete(station, player: player, trackInfo: trackInfo, undoCenter: undoCenter)
                    }
                }
            }
        }
        // The lens is above the navigation bar, so it has space also on a phone in landscape.
        .overlay { SeekLensOverlay(model: seekPress, moodbar: moodbar) }
        .task(id: seekBarLook.colorSource(player.moodbarSource), priority: .utility) {
            [source = seekBarLook.colorSource(player.moodbarSource)] in
            await moodbar.show(source)
        }
    }

    /// ADR 0058 item 99. A turn below a sheet does not open the full screen.
    private func turn(isLandscape: Bool) {
        let hasSheet = showingQueue || showingSongs || showingWallet || editedStation != nil || manualSheet != nil
        handleFullScreen(.turn(isLandscape: isLandscape, canOpen: player.hasPicture && !hasSheet))
    }

    private func handleFullScreen(_ event: VideoFullScreen.Event) {
        fullScreen.handle(event)
        if fullScreen.isOpen { fullScreenHasPicture = true }
    }

    /// ADR 0058 items 97 and 98: the picture shows in the cover square, in the position of the cover.
    private var cover: some View {
        Artwork(image: trackInfo.image)
            .overlay {
                if let aspect = player.pictureAspect, let videoPlayer = player.videoPlayer {
                    CoverVideo(player: videoPlayer, aspect: aspect, image: trackInfo.image,
                               isAttached: !fullScreenHasPicture) {
                        handleFullScreen(.tap)
                    } cover: {
                        Artwork(image: trackInfo.image)
                    }
                }
            }
    }

    // The title and the artist show on one line, so the artwork keeps its height (operator choice 2026-12-06).
    private var controls: some View {
        let model = player.playerScreenModel
        let links = trackInfo.playerLines
        // ADR 0019: the album of a track or the show of an episode.
        let thirdLine = trackInfo.albumText ?? links.showTitle
        let reservesThirdLine = PlayerLayout.reservesThirdLine(source: player.transport, item: player.queueView.current)
        return VStack(spacing: 4) {
            ZStack(alignment: .top) {
                // R-VIDEO-4 item 2: the source line of an HLS source does not make the cover smaller.
                if PlayerLayout.reservesSourceLine(source: player.transport) {
                    Color.clear.frame(height: titleLine + artistLine + sourceLine + 2 * textSpacing)
                }
                VStack(spacing: textSpacing) {
                    // The touch area of the title is above it, on the cover. A picture in the cover has its own tap.
                    PlayerLine(text: trackInfo.lines.title, route: links.title?.route, isAccent: links.titleAccent,
                               font: .title2.bold(), color: .primary, height: titleLine,
                               touchHeight: player.hasPicture ? PlayerLayout.minimumTouchHeight : PlayerLayout.touchHeight,
                               touchEdge: .top)
                        .accessibilityIdentifier("playerTitleLine")
                    if let artist = trackInfo.lines.artist {
                        PlayerLine(text: artist, route: links.artist?.route, isAccent: links.artistAccent,
                                   font: .title3, height: artistLine, touchHeight: PlayerLayout.minimumTouchHeight, touchEdge: nil)
                            .accessibilityIdentifier("playerArtistLine")
                    }
                    if let selection = player.sourceMenu {
                        // The touch area is above the line, so the line uses only the height of its text. Below a
                        // line with a page, it is below the line. Between the artist line and the third line, the line
                        // has the minimum touch height, and it covers no other line.
                        let isBelowLink = trackInfo.lines.artist == nil ? links.title != nil : links.artist != nil
                        let touchEdge: VerticalEdge? = thirdLine != nil || reservesThirdLine ? nil : isBelowLink ? .bottom : .top
                        PlayerSourceMenu(selection: selection, touchEdge: touchEdge, select: player.selectSource,
                                         selectQuality: player.selectQuality)
                            .equatable()
                            .padding(touchEdge == .top ? .top : .bottom,
                                     touchEdge == nil ? 0 : min(0, sourceLine - PlayerLayout.touchHeight))
                    }
                    if let thirdLine {
                        PlayerLine(text: thirdLine, route: links.release?.browserRoute, isAccent: links.releaseAccent,
                                   font: .subheadline, height: albumLine, touchHeight: PlayerLayout.touchHeight, touchEdge: .bottom)
                            .accessibilityIdentifier("playerAlbumLine")
                    } else if reservesThirdLine {
                        // The feed answer gives the text later, and then no line below it moves.
                        Color.clear.frame(height: albumLine)
                    }
                    // ADR 0031 rules 6 to 8: the date below the album, with no label. No line when there is no date.
                    if let date = trackInfo.lines.dateText() {
                        Text(date)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .accessibilityLabel(trackInfo.lines.dateAccessibilityLabel() ?? date)
                            .accessibilityIdentifier("publicationDate")
                    }
                    if player.liveItem != nil, player.liveItemIsLiveNow,
                       player.transport == .icecastStation || isAtLiveOffset {
                        LiveDot()
                    }
                    // ADR 0014 §Player screen: no status line while the stream plays.
                    if let status = model.status {
                        Text(status)
                            .font(.body)
                            .foregroundStyle(player.state.errorMessage == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(Color.danger))
                            .multilineTextAlignment(.center)
                            // The cover takes the height first. It becomes smaller, so the full text shows.
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("playbackStatus")
                    }
                    if let guid = trackInfo.song?.itemGuid { LibraryRowFailureLine(anchorID: guid) }
                }
            }
            // The text fills the space above the buttons, so a change in its line count moves no button.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            // The space below the slot has the touch area of the songs button.
            SeekSlotView(player: player, model: model, press: seekPress, moodbar: moodbar) { showingSongs = true }
                .padding(.bottom, 20)

            HStack(spacing: 32) {
                // ADR 0035 §The player screen item 4: a control that the source does not have is not shown,
                // and no other control moves into its position.
                sideButton(player.transport.leadingControl(hasWindow: model.windowRow != nil), identifier: "backButton")

                MainPlaybackButton(player: player, model: model, symbol: model.control.symbol, size: 80)

                // ADR 0035 §The HLS window item 8: **Go live** shows only behind the threshold.
                sideButton(player.transport.trailingControl(showsGoLive: model.windowRow?.showsGoLive == true),
                           identifier: "goLiveButton")
            }

            // ADR 0058 item 39: AirPlay, Info, the song state and Boost. Boost is the largest button.
            HStack(spacing: 24) {
                AudioRoutePicker()
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("Audio output")
                PlayerInfoMenu(
                    input: trackInfo.infoMenuInput(station: playingStation),
                    editStation: { editedStation = StationEditorTarget(station: playingStation) }
                )
                .equatable()
                PlayerStateMenu(
                    trackGuid: trackInfo.song?.itemGuid,
                    addTarget: trackInfo.song.map { LibraryAddTarget.track(feedGuid: $0.feedGuid, trackGuid: $0.itemGuid, group: $0.group) }
                )
                // ADR 0047 §The signals item 1: the play time of a station candidate grows with no published change,
                // so the heart reads it again each second.
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let heart = autoBoostHeart
                    let boostState = trackInfo.boost.boostButtonState
                    Button {
                        switch boostState {
                        case .openSheet: manualSheet = trackInfo.boost.manualSheet(position: player.episodeBoostPosition)
                        case .openWallet: showingWallet = true
                        case .inactive: break
                        }
                    } label: {
                        PlayerBoostHeart(
                            heart: heart, showsMark: trackInfo.boost.heartMarkShown,
                            sends: trackInfo.boost.autoBoostSends, reduceMotion: reduceMotion
                        )
                    }
                    // ADR 0047 §The signals item 6: with no wallet, the heart is gray but active.
                    .tint(boostState == .openWallet ? Color.secondary : nil)
                    .disabled(boostState == .inactive)
                    .accessibilityLabel("Boost")
                    .accessibilityHint(boostState == .openWallet ? Text("Set up a wallet to boost.") : Text(""))
                    .accessibilityValue(heart.accessibilityValue ?? "")
                    .accessibilityIdentifier("boostButton")
                }
                .task { await trackInfo.boost.refreshWalletConnection() }
                // ADR 0047 §Manual boost: the sheet keeps the track of the moment that it opened.
                .sheet(item: $manualSheet) { sheet in
                    BoostSheet(
                        boost: trackInfo.boost, sheet: sheet, overrideTargets: currentOverrideTargets(),
                        autoBoostLine: trackInfo.boost.autoBoostLine(for: player.plays.current, item: player.queueView.current)
                    )
                }
                .sheet(isPresented: $showingWallet, onDismiss: {
                    Task { await trackInfo.boost.refreshWalletConnection() }
                }) {
                    SettingsView(boostStatus: trackInfo.boost.status, opensWallet: true)
                        .environmentObject(trackInfo.boost)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Without a control, the button is not shown and keeps its position (ADR 0035 §The player screen item 4).
    private func sideButton(_ control: TransportSideControl?, identifier: String) -> some View {
        Button {
            switch control {
            case .previous: player.previousTrack()
            case .next: player.nextTrack()
            case .back: player.goBack()
            case .forward: player.goForward()
            case .goLive: player.goLive()
            case nil: break
            }
        } label: {
            Image(systemName: (control ?? .back).symbol)
                .font(.title2)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(control?.label ?? "")
        .accessibilityIdentifier(identifier)
        .opacity(control == nil ? 0 : 1)
        .disabled(control == nil)
        .accessibilityHidden(control == nil)
    }

    /// ADR 0047 §The signals: a queue track uses its play, and a station or a live item uses the trigger candidate.
    private var autoBoostHeart: AutoBoostHeart {
        guard player.transport.isOnDemand else { return trackInfo.boost.stationAutoBoostHeart(reduceMotion: reduceMotion) }
        return trackInfo.boost.autoBoostHeart(for: player.plays.current, item: player.queueView.current, reduceMotion: reduceMotion)
    }

    private func currentOverrideTargets() -> [BoostOverrideSheet.Target] {
        let targets = trackInfo.boost.overrideTargets(for: player.plays.current)
        if targets.isEmpty, let item = player.queueView.current {
            return [.init(target: .release(feedGuid: item.feedGuid), name: trackInfo.lines.album ?? item.title)]
        }
        return targets
    }
}

/// The title of the top bar (musicindex ADR 0173 R-PLAYERLINK-5). With a page, it is a button.
private struct PlayerBarTitle: View {
    let source: SourceName
    let open: (PlayerPage) -> Void

    var body: some View {
        Group {
            if let page = source.playerPage {
                Button { open(page) } label: {
                    text
                        .frame(minWidth: PlayerLayout.touchHeight, minHeight: PlayerLayout.touchHeight)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                text.accessibilityElement(children: .combine)
            }
        }
        .accessibilityIdentifier("playerBarTitle")
    }

    private var text: some View {
        VStack(spacing: 2) {
            Text(source.title)
                .font(.headline)
                .foregroundStyle(source.pageAccent ? Color.accentColor : Color.primary)
            if let subtitle = source.subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .lineLimit(1)
    }
}

/// The title line, the artist line or the third line (musicindex ADR 0173 R-PLAYERLINK-1 and R-PLAYERLINK-2). With a
/// route, the line is a button. Its touch area continues at `touchEdge`, or at the two edges with nil.
private struct PlayerLine: View {
    let text: String
    let route: BrowserRoute?
    let isAccent: Bool
    let font: Font
    var color = Color.secondary
    let height: Double
    /// The artist line uses the minimum of musicindex ADR 0068 R-TARGET-1, because it is between two other links.
    let touchHeight: Double
    let touchEdge: VerticalEdge?
    @Environment(\.openBrowserRoute) private var openBrowserRoute

    var body: some View {
        if let route {
            Button { openBrowserRoute(route) } label: {
                label
                    .frame(minWidth: PlayerLayout.touchHeight, minHeight: touchHeight,
                           alignment: touchEdge == .top ? .bottom : touchEdge == .bottom ? .top : .center)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(touchEdge == .top ? .top : touchEdge == .bottom ? .bottom : .vertical,
                     min(0, height - touchHeight) / (touchEdge == nil ? 2 : 1))
        } else {
            label
        }
    }

    private var label: some View {
        Text(text)
            .font(font)
            .foregroundStyle(isAccent ? Color.accentColor : color)
            .lineLimit(1)
            .frame(minHeight: height)
    }
}

private struct PlayerBoostHeart: View {
    let heart: AutoBoostHeart
    let showsMark: Bool
    let sends: Int
    let reduceMotion: Bool

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if reduceMotion {
                    PlayerBoostHeartSymbol(fill: heart.fill)
                } else {
                    PlayerBoostHeartSymbol(fill: heart.fill)
                        .symbolEffect(.bounce, value: sends)
                }
            }
            .frame(width: 60, height: 60)
            .overlay(alignment: .topTrailing) {
                if showsMark {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(Color.danger)
                }
            }
            // The amount line keeps its space with no amount, so the controls do not move when it shows.
            Text(heart.amount ?? 0, format: .number.locale(appLocale))
                .font(.caption)
                .monospacedDigit()
                .opacity(heart.amount == nil ? 0 : 1)
        }
        .accessibilityHidden(true)
    }
}

private struct PlayerBoostHeartSymbol: View {
    let fill: Double

    var body: some View {
        // The empty part shows the outline with the bolt in the button colour. The filled part shows the filled heart
        // with the bolt in the background colour. The two parts use one mask, so the bolt changes colour at the fill
        // line (operator choice, 2026-12-09).
        Image(systemName: "bolt.heart")
            .overlay {
                Image(systemName: "bolt.heart.fill")
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(Color(uiColor: .systemBackground), .tint)
                    .mask {
                        GeometryReader { geometry in
                            Rectangle()
                                .frame(height: geometry.size.height * fill)
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        }
                    }
            }
            // The outline and the fill use the same size.
            .font(.system(size: 34))
    }
}

/// The player screen draws again each second with the playback position. An open menu that draws again
/// pulses, so the menu draws again only when its items change (`Equatable`).
@MainActor
private struct PlayerInfoMenu: View, Equatable {
    let input: InfoMenuInput
    let editStation: () -> Void
    @Environment(\.openURL) private var openURL
    @Environment(\.openBrowserRoute) private var openBrowserRoute
    @State private var copyID: UUID?

    /// The closure is not compared. It reads the station when the listener taps the entry.
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.input == rhs.input
    }

    var body: some View {
        let state = infoMenuState(input: input, language: appLanguage)
        Menu {
            ForEach(state.groups, id: \.title) { group in
                Section(group.title) {
                    ForEach(Array(group.entries.enumerated()), id: \.offset) { _, entry in
                        Button(entry.label) {
                            switch entry.action {
                            case .openUrl(let text): if let url = URL(string: text) { openURL(url) }
                            case .copyText(let text):
                                UIPasteboard.general.string = text
                                copyID = UUID()
                            case .editStation: editStation()
                            case .openRelease: if let route = entry.action.browserRoute { openBrowserRoute(route) }
                            }
                        }
                    }
                }
            }
        } label: {
            Label("Info", systemImage: "info.circle")
                .labelStyle(.iconOnly)
                .font(.title2)
                .frame(width: 44, height: 44)
        }
        .disabled(!state.active)
        .accessibilityIdentifier("infoButton")
        .accessibilityValue(copyID == nil ? "" : "Copied")
        .overlay(alignment: .bottom) {
            if copyID != nil {
                Text("Copied")
                    .font(.caption)
                    .fixedSize()
                    .offset(y: 18)
                    .allowsHitTesting(false)
            }
        }
        .task(id: copyID) {
            guard copyID != nil else { return }
            do { try await Task.sleep(for: .seconds(2)) }
            catch { return }
            copyID = nil
        }
    }
}

@MainActor
private struct PlayerSourceMenu: View, Equatable {
    let selection: SourceSelection
    /// The side of the text with the remaining touch area. Nil gives the minimum touch height around the text.
    let touchEdge: VerticalEdge?
    let select: (SourceEntry) -> Void
    let selectQuality: (QualityEntry) -> Void

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.selection == rhs.selection && lhs.touchEdge == rhs.touchEdge
    }

    var body: some View {
        let label = selection.currentLabel ?? libraryItemWord(state: .downloaded, language: appLanguage)
        Menu {
            section(.format, title: selection.formatsTitle)
            section(.version, title: selection.versionsTitle)
            if !selection.qualityEntries.isEmpty {
                Section(selection.qualityTitle) {
                    ForEach(selection.qualityEntries, id: \.variant) { entry in
                        Toggle(entry.label, isOn: Binding(
                            get: { entry.isCurrent },
                            set: { _ in selectQuality(entry) }
                        ))
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(label)
                Image(systemName: "chevron.up.chevron.down")
                    .accessibilityHidden(true)
            }
            .font(.footnote)
            // The hierarchical style gives the tint color in a menu label.
            .foregroundStyle(Color.secondary)
            .lineLimit(1)
            .frame(minWidth: 44, minHeight: touchEdge == nil ? PlayerLayout.minimumTouchHeight : PlayerLayout.touchHeight,
                   alignment: touchEdge == nil ? .center : touchEdge == .top ? .bottom : .top)
            .contentShape(Rectangle())
        }
        // A menu that opens upward reverses its order without this.
        .menuOrder(.fixed)
        .menuActionDismissBehavior(.enabled)
        .accessibilityIdentifier("sourceLine")
    }

    @ViewBuilder
    private func section(_ group: SourceGroup, title: String) -> some View {
        let entries = selection.entries.filter { $0.group == group }
        if !entries.isEmpty {
            Section(title) {
                ForEach(entries, id: \.candidate) { entry in
                    Toggle(entry.label, isOn: Binding(
                        get: { entry.isCurrent },
                        set: { if $0 { select(entry) } }
                    ))
                }
            }
        }
    }
}

private struct Artwork: View {
    let image: UIImage?

    var body: some View {
        SquareLayout {
            Rectangle()
                .fill(Color(uiColor: .secondarySystemFill))
                .overlay {
                    if let image {
                        CoverArtwork(image: image)
                    } else {
                        Image(systemName: "radio")
                            .font(.system(size: 72, weight: .regular))
                            .foregroundStyle(.tertiary)
                    }
                }
                .artCorners()
        }
        .accessibilityHidden(!(AnimatedArtwork.exposesTestIdentifier && (image?.images?.count ?? 0) >= 2))
    }
}

/// Gives its content one square of `ArtworkSquare.side`, so the image, the fill and the clip have the same square.
private struct SquareLayout: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let side = ArtworkSquare.side(width: proposal.width.map(Double.init), height: proposal.height.map(Double.init))
        return CGSize(width: side, height: side)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let side = ArtworkSquare.side(width: Double(bounds.width), height: Double(bounds.height))
        let square = ProposedViewSize(width: side, height: side)
        for subview in subviews {
            subview.place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: square)
        }
    }
}

private struct AudioRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.prioritizesVideoDevices = false
        return view
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
#endif
