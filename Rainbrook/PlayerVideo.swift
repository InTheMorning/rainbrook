#if os(iOS)
import AVFoundation
import Combine
import SwiftUI

/// ADR 0058 items 97 to 100: the picture of the source that plays, in the cover square of the player.
struct CoverVideo<Cover: View>: View {
    let player: AVPlayer
    /// False while the full screen shows the picture. Only one layer has the player at a time.
    let isAttached: Bool
    let openFullScreen: () -> Void
    /// The cover shows above the layer until the first picture is ready. A layer with no opacity can stay black after
    /// it gets the player again.
    @ViewBuilder let cover: Cover
    @State private var isReady = false

    var body: some View {
        Button(action: openFullScreen) {
            ZStack {
                Color.black
                VideoLayer(player: isAttached ? player : nil, isReady: $isReady)
                if !isReady {
                    Color(uiColor: .systemBackground)
                    cover
                }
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

/// ADR 0058 item 99: the picture on the full screen. The interface turns with the phone.
struct FullScreenVideo: View {
    let player: AVPlayer?
    @Environment(\.dismiss) private var dismiss
    @State private var isReady = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.black.ignoresSafeArea()
            VideoLayer(player: player, isReady: $isReady)
                .ignoresSafeArea()
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.body.bold())
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.5), in: Circle())
            }
            .accessibilityLabel("Close")
            .accessibilityIdentifier("closeFullScreen")
            .padding(8)
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .accessibilityAction(.escape) { dismiss() }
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
