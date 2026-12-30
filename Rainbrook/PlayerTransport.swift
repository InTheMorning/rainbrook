#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

extension RadioPlayer {
    var playerScreenModel: PlayerScreenView {
        playerScreen(input: PlayerScreenInput(
            state: state,
            hasSavedStream: StationsModel.shared.selected != nil || liveItem != nil,
            waitingForNetwork: waitingForNetwork,
            source: transport,
            window: window,
            position: position,
            durationSeconds: trackDuration
        ), language: appLanguage)
    }
}

struct MainPlaybackButton: View {
    let player: RadioPlayer
    let model: PlayerScreenView
    let symbol: String
    let size: CGFloat
    var onUse: () -> Void = {}

    var body: some View {
        Button {
            onUse()
            switch model.control {
            case .play: player.playFromControls()
            case .pause: player.pause()
            case .stop: player.stop()
            }
        } label: {
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                // ADR 0014 §Player screen: an opacity pulse while the app connects. The pulse moves no item.
                .symbolEffect(.pulse, options: .repeating, isActive: model.isConnecting)
        }
        .disabled(!model.isControlEnabled)
        .accessibilityLabel(label)
        .accessibilityValue(model.isConnecting ? "Connecting" : "")
        .accessibilityIdentifier("playbackButton")
    }

    private var label: String {
        switch model.control {
        case .play: return appText("Play")
        case .pause: return appText("Pause")
        case .stop: return appText("Stop")
        }
    }
}

struct TrackSeekRow: View {
    let player: RadioPlayer
    let row: SeekRow?
    /// ADR 0035 §The songs of an episode item 7: the songs that have marks on the bar.
    let songs: EpisodeSongList
    var timeStyle = AnyShapeStyle(.textMuted)
    var onUse: () -> Void = {}
    var onDragChanged: (Bool) -> Void = { _ in }
    /// Opens the song list. Nil gives no button (item 12).
    var onShowSongs: (() -> Void)?
    /// The player screen shows the bar of musicindex ADR 0176 with its lens. Nil gives the system slider of full screen
    /// (R-MOODBAR-2 item 5).
    var press: SeekPressModel?
    var moodbar: MoodbarModel?
    @AppStorage(SeekBarLook.key) private var look = SeekBarLook.initial
    @State private var seekDraft: Double?
    @State private var isDragging = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            if let row, let duration = player.trackDuration {
                bar(row: row, duration: duration)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Position")
                    .accessibilityValue(row.spokenValue)
                    .accessibilityAdjustableAction { direction in
                        let position = row.fraction * duration
                        switch direction {
                        case .increment:
                            player.seekTrack(to: position + 15)
                            onUse()
                        case .decrement:
                            player.seekTrack(to: position - 15)
                            onUse()
                        @unknown default: break
                        }
                    }
                    .accessibilityIdentifier("trackSeekBar")
                    .id(player.queueView.current?.id)
                    .onDisappear {
                        seekDraft = nil
                        setDragging(false)
                    }
            } else {
                Color.clear.frame(height: 44)
            }
            if let onShowSongs, !songs.rows.isEmpty {
                // A large text does not fit between the times. The button then goes below them.
                if dynamicTypeSize.isAccessibilitySize {
                    times
                    songsButton(onShowSongs)
                } else {
                    // The touch area continues below the slot, so the button does not change the height of the slot.
                    times.overlay(alignment: .top) { songsButton(onShowSongs).opacity(isSeekCanceled ? 0 : 1) }
                }
            } else {
                times
            }
        }
    }

    @ViewBuilder
    private func bar(row: SeekRow, duration: Double) -> some View {
        if let press, let moodbar {
            let touched = player.queueView.current?.id
            MoodSeekBar(model: press, moodbar: moodbar, look: look, position: row.fraction * duration, duration: duration) {
                // The player can go to the next track before SwiftUI removes this bar.
                guard player.queueView.current?.id == touched else { return }
                player.seekTrack(to: $0)
            }
                .overlay {
                    switch look {
                    case .colors: SongMarks(fractions: songs.marks, inset: 0, height: 4, offset: 18)
                    case .plain: SongMarks(fractions: songs.marks)
                    }
                }
                .accessibilityElement()
        } else {
            Slider(
                value: Binding(
                    get: {
                        playerSeekRow(position: seekDraft ?? row.fraction * duration, durationSeconds: duration, language: appLanguage).fraction * duration
                    },
                    set: { seekDraft = $0 }
                ),
                in: 0...duration
            ) { editing in
                if !editing, let draft = seekDraft {
                    player.seekTrack(to: draft)
                    seekDraft = nil
                }
                setDragging(editing)
            }
            .overlay { SongMarks(fractions: songs.marks) }
        }
    }

    /// musicindex ADR 0176 R-SEEKZOOM-1 item 4: the finger is far below the bar.
    private var isSeekCanceled: Bool { press?.press?.isCanceled == true }

    /// The times follow the touch on the bar of the player screen.
    private var shownRow: SeekRow? {
        guard let position = press?.press?.releasePosition, let duration = player.trackDuration else { return row }
        return playerSeekRow(position: position, durationSeconds: duration, language: appLanguage)
    }

    private var times: some View {
        HStack {
            time(shownRow?.elapsed)
            Spacer()
            time(shownRow?.remaining)
        }
        .opacity(isSeekCanceled ? 0 : 1)
        .overlay {
            if isSeekCanceled {
                Text("Release: no seek")
                    .font(.footnote)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityHidden(true)
            }
        }
    }

    private func time(_ text: String?) -> some View {
        Text(text ?? " ")
            .font(.footnote.monospacedDigit())
            .foregroundStyle(timeStyle)
            .accessibilityHidden(true)
    }

    private func songsButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(songs.buttonText, systemImage: "music.note.list")
                .font(.subheadline.monospacedDigit())
                .lineLimit(1)
                .frame(minWidth: 44, minHeight: 44, alignment: dynamicTypeSize.isAccessibilitySize ? .center : .top)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier("songsButton")
    }

    private func setDragging(_ editing: Bool) {
        guard isDragging != editing else { return }
        isDragging = editing
        onDragChanged(editing)
    }
}

/// One mark at the start of each song. The marks are not a control.
private struct SongMarks: View {
    let fractions: [Double]
    /// The center of the thumb of the system slider moves between two positions at this distance from the ends.
    var inset: CGFloat = 14
    var height: CGFloat = 10
    /// The mark is below the track, so the thumb does not hide it.
    var offset: CGFloat = 13

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width - inset * 2
            ForEach(fractions.indices, id: \.self) { index in
                Capsule()
                    .fill(.tint)
                    .frame(width: 2, height: height)
                    .position(x: inset + width * fractions[index], y: geometry.size.height / 2 + offset)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct WindowSeekRow: View {
    let player: RadioPlayer
    let row: WindowRow?
    var timeStyle = AnyShapeStyle(.textMuted)
    var onUse: () -> Void = {}
    var onDragChanged: (Bool) -> Void = { _ in }
    @State private var seekDraft: Double?
    @State private var isDragging = false

    var body: some View {
        VStack(spacing: 0) {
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
                    setDragging(editing)
                }
                .frame(minHeight: 44)
                .accessibilityLabel("Position")
                .accessibilityValue(
                    player.window.map { appText("%@ behind live", playTimeSpoken(seconds: $0.distanceBehind(position: row.position), language: appLanguage)) } ?? ""
                )
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment:
                        player.seek(to: row.position + hlsWindowBackSeconds())
                        onUse()
                    case .decrement:
                        player.goBack()
                        onUse()
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier("seekBar")
                // A new item removes the bar. A draft of the item before it must not move the new item.
                .onDisappear {
                    seekDraft = nil
                    setDragging(false)
                }
            } else {
                Color.clear.frame(height: 44)
            }
            Text(row?.behindLive ?? " ")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(timeStyle)
                .accessibilityLabel(row?.spokenBehindLive ?? "")
                .accessibilityHidden(row?.behindLive == nil)
                .accessibilityIdentifier("behindLive")
        }
    }

    private func setDragging(_ editing: Bool) {
        guard isDragging != editing else { return }
        isDragging = editing
        onDragChanged(editing)
    }
}

/// musicindex ADR 0165 R-VIDEO-4 item 1: the slot of the seek row. It has one height for each source.
struct SeekSlotView: View {
    let player: RadioPlayer
    let model: PlayerScreenView
    let press: SeekPressModel
    let moodbar: MoodbarModel
    let onShowSongs: () -> Void
    @ScaledMetric(relativeTo: .subheadline) private var textLine = 20.0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The empty content takes no input and has no accessibility element.
        Color.clear
            .frame(height: PlayerLayout.seekSlotHeight(textLine: textLine,
                                                       isAccessibilitySize: dynamicTypeSize.isAccessibilitySize))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .overlay(alignment: .top) {
                switch PlayerLayout.SeekSlot(source: player.transport) {
                case .track:
                    TrackSeekRow(player: player, row: model.seekRow, songs: player.songList, onShowSongs: onShowSongs,
                                 press: press, moodbar: moodbar)
                case .window:
                    WindowSeekRow(player: player, row: model.windowRow)
                case .empty:
                    EmptyView()
                }
            }
    }
}

#endif
