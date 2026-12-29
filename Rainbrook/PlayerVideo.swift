#if os(iOS)
import AVFoundation
import Combine
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// ADR 0058 items 97 to 100: the picture of the source that plays, in the cover square of the player.
struct CoverVideo<Cover: View>: View {
    let player: AVPlayer
    let aspect: Double
    /// The cover of the item, for the blurred copy behind the picture.
    let image: UIImage?
    /// False while the full screen shows the picture. Only one layer has the player at a time.
    let isAttached: Bool
    let openFullScreen: () -> Void
    /// The cover shows above the layer until the first picture is ready. A layer with no opacity can stay black after
    /// it gets the player again.
    @ViewBuilder let cover: Cover
    @State private var isReady = false

    var body: some View {
        Button(action: openFullScreen) {
            GeometryReader { geometry in
                let side = min(geometry.size.width, geometry.size.height)
                let picture = ArtworkSquare.picture(aspect: aspect, side: Double(side))
                ZStack {
                    BlurredCover(image: image, side: side)
                    VideoLayer(player: isAttached ? player : nil, isReady: $isReady)
                        .frame(width: picture.width, height: picture.height)
                        .artCorners()
                    if !isReady {
                        Color(uiColor: .systemBackground)
                        cover
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
        }
        .buttonStyle(.plain)
        .artCorners()
        .allowsHitTesting(isReady)
        .accessibilityLabel("Full Screen")
        .accessibilityHidden(!isReady)
        .accessibilityIdentifier("coverVideo")
    }
}

/// A still, blurred copy of the cover, or the neutral fill with no cover (ADR 0058 item 97).
private struct BlurredCover: View {
    let image: UIImage?
    let side: CGFloat

    var body: some View {
        Rectangle()
            .fill(Color(uiColor: .secondarySystemFill))
            // The fill is transparent, and the cover square below it has the same fill.
            .background(Color(uiColor: .systemBackground))
            .overlay {
                if let image {
                    // An animated cover shows its first image.
                    Image(uiImage: image.images?.first ?? image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: side, height: side)
                        .blur(radius: side / 12, opaque: true)
                        // One stored picture, so the blur is not calculated for each picture of the video.
                        .drawingGroup(opaque: true)
                }
            }
            .clipped()
    }
}

/// ADR 0058 item 99: the picture on the full screen. The interface turns with the phone.
struct FullScreenVideo: View {
    @ObservedObject var player: RadioPlayer
    @ObservedObject var progress: PlaybackProgress
    let onTurn: (_ isLandscape: Bool) -> Void
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isReady = false
    @State private var controls = VideoControls()

    private var assistiveControlIsOn: Bool {
        UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VideoLayer(player: player.videoPlayer, isReady: $isReady)
                .ignoresSafeArea()
            Color.clear
                .contentShape(Rectangle())
                .ignoresSafeArea()
                .onTapGesture { handle(.tap) }
                .accessibilityHidden(true)

            transportControls
                .opacity(controls.isVisible ? 1 : 0)
                .allowsHitTesting(controls.isVisible)
                .accessibilityHidden(!controls.isVisible)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: controls.isVisible)
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .accessibilityAction(.escape) { dismiss() }
        // The player screen is not in the window now, so the full screen also reports the turn.
        .onChange(of: verticalSizeClass) { _, sizeClass in onTurn(sizeClass == .compact) }
        .onAppear {
            handle(.open(isPlaying: player.state == .playing, assistiveControlIsOn: assistiveControlIsOn))
        }
        .onChange(of: player.state == .playing) { _, isPlaying in
            handle(.playbackChanged(isPlaying: isPlaying))
        }
        .onReceive(NotificationCenter.default.publisher(for: UIAccessibility.voiceOverStatusDidChangeNotification)
            .merge(with: NotificationCenter.default.publisher(for: UIAccessibility.switchControlStatusDidChangeNotification))) { _ in
            handle(.assistiveControlChanged(isOn: assistiveControlIsOn))
        }
        .task(id: controls.deadline) { [deadline = controls.deadline] in
            guard let deadline else { return }
            do { try await Task.sleep(until: deadline, clock: .continuous) }
            catch { return }
            guard !Task.isCancelled, controls.deadline == deadline else { return }
            handle(.time)
        }
    }

    private var transportControls: some View {
        let model = player.playerScreenModel
        return ZStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.body.bold())
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.5), in: Circle())
            }
            .accessibilityLabel("Close")
            .accessibilityIdentifier("closeFullScreen")
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            MainPlaybackButton(player: player, model: model, symbol: model.control.plainSymbol, size: 64) { handle(.useControl) }
                .padding(12)
                .background {
                    Circle().fill(.black.opacity(0.65)).allowsHitTesting(false)
                }

            seekControls(model)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .tint(.white)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private func seekControls(_ model: PlayerScreenView) -> some View {
        if transportSeekRange(source: player.transport) == .item, let row = model.seekRow {
            TrackSeekRow(player: player, row: row, songs: player.songList, timeStyle: AnyShapeStyle(.white),
                         onUse: { handle(.useControl) }, onDragChanged: { handle(.dragChanged($0)) })
                .modifier(VideoSeekBackdrop())
        } else if transportHasWindow(source: player.transport), let row = model.windowRow,
                  row.latestPosition > row.start {
            WindowSeekRow(player: player, row: row, timeStyle: AnyShapeStyle(.white),
                          onUse: { handle(.useControl) }, onDragChanged: { handle(.dragChanged($0)) })
                .modifier(VideoSeekBackdrop())
        }
    }

    private func handle(_ event: VideoControls.Event) {
        controls.handle(event, at: .now)
    }
}

private struct VideoSeekBackdrop: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 8)
            .background {
                LinearGradient(colors: [.clear, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: [.horizontal, .bottom])
                    .allowsHitTesting(false)
            }
    }
}

/// The full picture with its own proportions. In the background the layer has no player, so the sound continues and
/// the picture stops (ADR 0058 item 100).
private struct VideoLayer: UIViewRepresentable {
    let player: AVPlayer?
    @Binding var isReady: Bool

    func makeUIView(context: Context) -> LayerView {
        let view = LayerView()
        view.onReady = { [$isReady] in $isReady.wrappedValue = $0 }
        view.source = player
        return view
    }

    func updateUIView(_ view: LayerView, context: Context) {
        if view.source !== player { view.source = player }
    }

    static func dismantleUIView(_ view: LayerView, coordinator: ()) {
        view.source = nil
    }

    final class LayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }

        var onReady: (Bool) -> Void = { _ in }
        var source: AVPlayer? { didSet { attach() } }
        private var isInBackground = UIApplication.shared.applicationState == .background
        private var subscriptions: Set<AnyCancellable> = []

        private var playerLayer: AVPlayerLayer? { layer as? AVPlayerLayer }

        init() {
            super.init(frame: .zero)
            // The button of the cover square gets the tap.
            isUserInteractionEnabled = false
            playerLayer?.videoGravity = .resizeAspect
            playerLayer?.publisher(for: \.isReadyForDisplay)
                .removeDuplicates()
                .receive(on: DispatchQueue.main)
                .sink { [weak self] ready in self?.onReady(ready) }
                .store(in: &subscriptions)
            let center = NotificationCenter.default
            center.publisher(for: UIApplication.didEnterBackgroundNotification)
                .sink { [weak self] _ in self?.setBackground(true) }
                .store(in: &subscriptions)
            center.publisher(for: UIApplication.willEnterForegroundNotification)
                .sink { [weak self] _ in self?.setBackground(false) }
                .store(in: &subscriptions)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        private func setBackground(_ value: Bool) {
            isInBackground = value
            attach()
        }

        private func attach() {
            playerLayer?.player = isInBackground ? nil : source
        }
    }
}
#endif
