#if os(iOS)
import AVKit
import MusicIndexFFI
import SwiftUI
import RainbrookCore

@MainActor
struct PlayerView: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    @ObservedObject var player: RadioPlayer
    @ObservedObject var trackInfo: TrackInfoModel
    /// ADR 0054 §The station list: Play is active only with a selected station.
    private var selectedStation: StationRow? { StationsModel.shared.selected }
    @State private var showingQueue = false
    @State private var editedStation: StationEditorTarget?
    @State private var showingBoost = false
    @State private var showingWallet = false
    /// ADR 0035 §The HLS window item 6: the bar position during a drag. The seek occurs when the listener releases the bar.
    @State private var seekDraft: Double?
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(player: RadioPlayer, trackInfo: TrackInfoModel) {
        self.player = player
        self.trackInfo = trackInfo
    }

    private var model: PlayerScreenView {
        playerScreen(input: PlayerScreenInput(
            state: player.state,
            hasSavedStream: selectedStation != nil || player.liveItem != nil,
            waitingForNetwork: player.waitingForNetwork,
            source: player.transport,
            window: player.window,
            position: player.position,
            durationSeconds: player.trackDuration
        ))
    }

    private var sourceName: SourceName {
        MusicIndexFFI.sourceName(
            liveItem: player.liveItem,
            queueContextTitle: player.transport == .track ? player.queueView.contextTitle : nil,
            stationName: selectedStation?.name, appName: "Rainbrook"
        )
    }

    private var playingStation: StationRow? {
        guard BoostShowState.stationPlays(
            transportIsTrack: player.transport == .track, liveItemPlays: player.liveItem != nil, state: player.state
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
                        Artwork(image: trackInfo.image)
                            .layoutPriority(1)
                        controls
                    }
                } else {
                    VStack(spacing: 20) {
                        Artwork(image: trackInfo.image)
                            .layoutPriority(1)
                        controls
                    }
                }
            }
            .padding(24)
            .undoPill(priority: 1)
            .libraryRowActions(player: player)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(sourceName.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text(sourceName.title)
                            .font(.headline)
                        if let subtitle = sourceName.subtitle {
                            Text(subtitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                    .accessibilityElement(children: .combine)
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.down")
                    }
                    .accessibilityLabel("Close the player")
                }
                if player.queueView.current != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { showingQueue = true } label: {
                            Label("Up Next", systemImage: "list.bullet")
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityIdentifier("queueButton")
                    }
                }
            }
            .sheet(isPresented: $showingQueue) {
                QueueView(player: player)
            }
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
    }

    // The title and the artist show on one line, so the artwork keeps its height (operator choice 2026-12-06).
    private var controls: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Text(trackInfo.lines.title)
                    .font(.title2.bold())
                    .lineLimit(1)
                if let artist = trackInfo.lines.artist {
                    Text(artist)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                // ADR 0019: show the album below the artist. No line when there is no album.
                if let album = trackInfo.lines.album {
                    Text(album)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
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
                        .accessibilityIdentifier("playbackStatus")
                }
                // ADR 0054 §The source sequence item 17: show when a source after the first plays.
                if player.usingAlternateStream {
                    Text("Alternate stream")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("alternateStream")
                }
            }
            // The text fills the space above the buttons, so a change in its line count moves no button.
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            // ADR 0035 §The player screen item 4: an HLS station keeps the row of the window while it is stopped.
            // A source with no window has no row, and the main control stays at the bottom of the text space.
            if transportSeekRange(source: player.transport) == .item {
                trackSeekRow(model.seekRow)
            } else if transportHasWindow(source: player.transport) {
                windowRow(model.windowRow)
            }

            HStack(spacing: 32) {
                // ADR 0035 §The player screen item 4: a control that the source does not have is not shown,
                // and no other control moves into its position.
                Button {
                    if transportPreviousNext(source: player.transport) == .queueTracks {
                        player.previousTrack()
                    } else {
                        player.goBack()
                    }
                } label: {
                    Image(systemName: transportPreviousNext(source: player.transport) == .queueTracks ? "backward.end.fill" : "gobackward.15")
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(transportPreviousNext(source: player.transport) == .queueTracks ? "Previous" : "Back 15 seconds")
                .accessibilityIdentifier("backButton")
                .opacity(transportPreviousNext(source: player.transport) == .queueTracks || model.windowRow != nil ? 1 : 0)
                .disabled(transportPreviousNext(source: player.transport) != .queueTracks && model.windowRow == nil)
                .accessibilityHidden(transportPreviousNext(source: player.transport) != .queueTracks && model.windowRow == nil)

                Button {
                    switch model.control {
                    case .play: player.playFromControls()
                    case .pause: player.pause()
                    case .stop: player.stop()
                    }
                } label: {
                    Image(systemName: Self.controlSymbol(model.control))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 80, height: 80)
                        // ADR 0014 §Player screen: an opacity pulse while the app connects. The pulse moves no item.
                        .symbolEffect(.pulse, options: .repeating, isActive: model.isConnecting)
                }
                .disabled(!model.isControlEnabled)
                .accessibilityLabel(Self.controlLabel(model.control))
                .accessibilityValue(model.isConnecting ? "Connecting" : "")
                .accessibilityIdentifier("playbackButton")

                // ADR 0035 §The HLS window item 8: **Go live** shows only behind the threshold.
                Button {
                    if transportPreviousNext(source: player.transport) == .queueTracks {
                        player.nextTrack()
                    } else {
                        player.goLive()
                    }
                } label: {
                    Image(systemName: transportPreviousNext(source: player.transport) == .queueTracks ? "forward.end.fill" : "forward.end")
                        .font(.title2)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(transportPreviousNext(source: player.transport) == .queueTracks ? "Next" : "Go live")
                .accessibilityIdentifier("goLiveButton")
                .opacity(transportPreviousNext(source: player.transport) == .queueTracks || model.windowRow?.showsGoLive == true ? 1 : 0)
                .disabled(transportPreviousNext(source: player.transport) != .queueTracks && model.windowRow?.showsGoLive != true)
                .accessibilityHidden(transportPreviousNext(source: player.transport) != .queueTracks && model.windowRow?.showsGoLive != true)
            }

            // ADR 0048 item 39: AirPlay, Info, the song state and Boost. Boost is the largest button.
            HStack(spacing: 24) {
                AudioRoutePicker()
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("Audio output")
                PlayerInfoMenu(
                    input: trackInfo.infoMenuInput(station: playingStation),
                    editStation: { editedStation = StationEditorTarget(station: playingStation) }
                )
                .equatable()
                TrackStateControl(
                    trackGuid: trackInfo.song?.itemGuid, title: trackInfo.song?.title ?? "",
                    addTarget: trackInfo.song.map { LibraryAddTarget.track(feedGuid: $0.feedGuid, trackGuid: $0.itemGuid, group: $0.group) }
                ) { state, tap in
                    LibraryStateIcon(state: state ?? .notInLibrary, tap: tap, hasColumn: true)
                        .frame(width: 44, height: 44)
                        .accessibilityIdentifier("songStateButton")
                }
                // ADR 0047 §The signals item 1: the play time of a station candidate grows with no published change,
                // so the heart reads it again each second.
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let heart = autoBoostHeart
                    let boostState = trackInfo.boost.boostButtonState
                    Button {
                        switch boostState {
                        case .openSheet: showingBoost = true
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
                .sheet(isPresented: $showingBoost) {
                    BoostSheet(
                        boost: trackInfo.boost, overrideTargets: currentOverrideTargets(),
                        autoBoostLine: trackInfo.boost.autoBoostLine(for: player.plays.current)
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

    /// ADR 0047 §The signals: a queue track uses its play, and a station or a live item uses the trigger candidate.
    private var autoBoostHeart: AutoBoostHeart {
        guard player.transport == .track else { return trackInfo.boost.stationAutoBoostHeart(reduceMotion: reduceMotion) }
        return trackInfo.boost.autoBoostHeart(for: player.plays.current, reduceMotion: reduceMotion)
    }

    private func currentOverrideTargets() -> [BoostOverrideSheet.Target] {
        let targets = trackInfo.boost.overrideTargets(for: player.plays.current)
        if targets.isEmpty, let item = player.queueView.current {
            return [.init(target: .release(feedGuid: item.feedGuid), name: trackInfo.lines.album ?? item.title)]
        }
        return targets
    }

    private func trackSeekRow(_ row: SeekRow?) -> some View {
        VStack(spacing: 4) {
            if let row, let duration = player.trackDuration {
                Slider(
                    value: Binding(
                        get: {
                            playerSeekRow(position: seekDraft ?? row.fraction * duration, durationSeconds: duration).fraction * duration
                        },
                        set: { seekDraft = $0 }
                    ),
                    in: 0...duration
                ) { editing in
                    if !editing, let draft = seekDraft {
                        player.seekTrack(to: draft)
                        seekDraft = nil
                    }
                }
                .frame(minHeight: 44)
                .accessibilityLabel("Position")
                .accessibilityValue(row.spokenValue)
                .accessibilityAdjustableAction { direction in
                    let position = row.fraction * duration
                    switch direction {
                    case .increment: player.seekTrack(to: position + 15)
                    case .decrement: player.seekTrack(to: position - 15)
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier("trackSeekBar")
                .id(player.queueView.current?.id)
                .onDisappear { seekDraft = nil }
            } else {
                Color.clear.frame(height: 44)
            }
            HStack {
                Text(row?.elapsed ?? " ")
                Spacer()
                Text(row?.remaining ?? " ")
            }
            .font(.footnote.monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
    }

    private static func controlSymbol(_ control: MainControl) -> String {
        switch control {
        case .play: return "play.circle.fill"
        case .pause: return "pause.circle.fill"
        case .stop: return "stop.circle.fill"
        }
    }

    private static func controlLabel(_ control: MainControl) -> String {
        switch control {
        case .play: return "Play"
        case .pause: return "Pause"
        case .stop: return "Stop"
        }
    }

    /// ADR 0035 §The HLS window: the seek bar and the distance line. With no row, the space stays and shows nothing.
    private func windowRow(_ row: WindowRow?) -> some View {
        VStack(spacing: 4) {
            if let row, row.latestPosition > row.start {
                Slider(
                    value: Binding(
                        // The window moves during a drag, so the draft stays in the window.
                        get: { player.window?.clamp(position: seekDraft ?? row.barPosition) ?? row.barPosition },
                        set: { seekDraft = $0 }
                    ),
                    in: row.start...row.latestPosition
                ) { editing in
                    // Item 6: the seek occurs when the listener releases the bar.
                    if !editing, let draft = seekDraft {
                        player.seek(to: draft)
                        seekDraft = nil
                    }
                }
                .frame(minHeight: 44)
                .accessibilityLabel("Position")
                .accessibilityValue(
                    player.window.map { playTimeSpoken(seconds: $0.distanceBehind(position: row.position)) + " behind live" } ?? ""
                )
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: player.seek(to: row.position + hlsWindowBackSeconds())
                    case .decrement: player.goBack()
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier("seekBar")
                // A new item removes the bar. A draft of the item before it must not move the new item.
                .onDisappear { seekDraft = nil }
            } else {
                Color.clear.frame(height: 44)
            }
            Text(row?.behindLive ?? " ")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityLabel(row?.spokenBehindLive ?? "")
                .accessibilityHidden(row?.behindLive == nil)
                .accessibilityIdentifier("behindLive")
        }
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
            Text(heart.amount ?? 0, format: .number)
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
        let state = infoMenuState(input: input)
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

private struct Artwork: View {
    let image: UIImage?

    var body: some View {
        SquareLayout {
            Rectangle()
                .fill(Color(uiColor: .secondarySystemFill))
                .overlay {
                    if let image, (image.images?.count ?? 0) >= 2 {
                        AnimatedArtwork(image: image)
                    } else if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "radio")
                            .font(.system(size: 72, weight: .regular))
                            .foregroundStyle(.tertiary)
                    }
                }
                .artCorners()
        }
        .accessibilityHidden(true)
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

/// Shows an animated image in a `UIImageView`, because SwiftUI `Image` does not animate it.
/// ADR 0015 §Display. The view fills and clips like the still image.
private struct AnimatedArtwork: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        return view
    }

    /// Keeps the animated image that the view shows, so an update with the same image changes nothing.
    final class Coordinator {
        var shownImage: UIImage?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    /// The view plays the frames with `animationImages`, not with an animated `UIImage` in `image`.
    /// With an animated `image`, UIKit makes the frames again at each size change. On 2026-10-07 a
    /// layout change from the keyboard made one frame nil, and UIKit stopped the app
    /// (`-[UIImageView _setImageViewContentsForAnimatedImage:]`). The frames of `animationImages`
    /// stay as decoded.
    func updateUIView(_ uiView: UIImageView, context: Context) {
        guard context.coordinator.shownImage !== image else { return }
        context.coordinator.shownImage = image
        let frames = (image.images ?? []).filter { $0.cgImage != nil }
        uiView.stopAnimating()
        uiView.image = frames.first
        uiView.animationImages = frames.count >= 2 ? frames : nil
        uiView.animationDuration = image.duration
        uiView.animationRepeatCount = 0
        if frames.count >= 2 {
            uiView.startAnimating()
        }
    }

    static func dismantleUIView(_ uiView: UIImageView, coordinator: Coordinator) {
        uiView.stopAnimating()
        uiView.animationImages = nil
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
