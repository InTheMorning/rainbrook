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

    private var symbol: String {
        switch model.control {
        case .play: return "play.fill"
        case .pause: return "pause.fill"
        case .stop: return "stop.fill"
        }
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
    var timeStyle = AnyShapeStyle(.secondary)
    var onUse: () -> Void = {}
    var onDragChanged: (Bool) -> Void = { _ in }
    @State private var seekDraft: Double?
    @State private var isDragging = false

    var body: some View {
        VStack(spacing: 4) {
            if let row, let duration = player.trackDuration {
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
            HStack {
                Text(row?.elapsed ?? " ")
                Spacer()
                Text(row?.remaining ?? " ")
            }
            .font(.footnote.monospacedDigit())
            .foregroundStyle(timeStyle)
            .accessibilityHidden(true)
        }
    }

    private func setDragging(_ editing: Bool) {
        guard isDragging != editing else { return }
        isDragging = editing
        onDragChanged(editing)
    }
}

struct WindowSeekRow: View {
    let player: RadioPlayer
    let row: WindowRow?
    var timeStyle = AnyShapeStyle(.secondary)
    var onUse: () -> Void = {}
    var onDragChanged: (Bool) -> Void = { _ in }
    @State private var seekDraft: Double?
    @State private var isDragging = false

    var body: some View {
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

#endif
