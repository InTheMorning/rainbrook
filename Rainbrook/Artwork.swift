#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// musicindex ADR 0021 R-ART-2 and ADR 0122 R-CLIENT-5: missing art shows the logo shape in the entity color of the
/// item, at each dimension. The shape has no icon and no letters.
struct BrowserArtwork: View {
    let cover: Cover?
    let color: ColorTokens.Pair
    var size: CGFloat? = 44

    var body: some View {
        ArtworkBox(size: size)
            .modifier(ArtworkImage(cover: cover, width: size) {
                MarkShape()
                    .fill(Color(token: color).opacity(MarkShape.entityOpacity))
                    .aspectRatio(MarkShape.aspectRatio, contentMode: .fit)
            })
            .artCorners()
            .accessibilityHidden(!(AnimatedArtwork.exposesTestIdentifier && cover?.url == UITestLaunchData.animatedCover))
    }
}

struct EntityArtworkView: View {
    let artwork: EntityCoverArtwork
    let color: ColorTokens.Pair
    var size: CGFloat? = 44
    var roundImage = false

    var body: some View {
        switch artwork {
        case .image(let cover):
            if roundImage {
                BrowserArtwork(cover: cover, color: color, size: size).clipShape(Circle())
            } else {
                BrowserArtwork(cover: cover, color: color, size: size)
            }
        case .mosaic(let cells):
            ArtworkBox(size: size)
                .overlay {
                    GeometryReader { geometry in
                        let width = geometry.size.width / 2
                        grid(cells, width: width, height: width / MarkShape.aspectRatio)
                            .clipShape(MarkShape())
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .accessibilityHidden(true)
        case .grid(let cells):
            ArtworkBox(size: size)
                .overlay {
                    GeometryReader { geometry in
                        grid(cells, width: geometry.size.width / 2, height: geometry.size.height / 2)
                    }
                }
                .artCorners()
                .accessibilityHidden(true)
        case .placeholder:
            BrowserArtwork(cover: nil, color: color, size: size)
        }
    }

    private func grid(_ cells: [Cover?], width: CGFloat, height: CGFloat) -> some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            GridRow {
                cell(cells[0], width: width, height: height)
                cell(cells[1], width: width, height: height)
            }
            GridRow {
                cell(cells[2], width: width, height: height)
                cell(cells[3], width: width, height: height)
            }
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func cell(_ cover: Cover?, width: CGFloat, height: CGFloat) -> some View {
        Color.clear.frame(width: width, height: height)
            .modifier(ArtworkImage(cover: cover, width: width) {
                Color(token: color).opacity(MarkShape.entityOpacity)
            })
    }
}

private struct ArtworkBox: View {
    let size: CGFloat?

    var body: some View {
        if let size {
            Color.clear.frame(width: size, height: size)
        } else {
            Color.clear.aspectRatio(1, contentMode: .fit)
        }
    }
}

extension EntityCoverArtwork {
    init(cover: Cover?) {
        self = cover.map(Self.image) ?? .placeholder
    }
}

private struct ArtworkImage<Placeholder: View>: ViewModifier {
    let cover: Cover?
    let width: CGFloat?
    @ViewBuilder let placeholder: () -> Placeholder
    @Environment(\.displayScale) private var displayScale
    @State private var measuredWidth: CGFloat = 0
    @State private var image: UIImage?
    @State private var loadedCover: Cover?

    private var request: CoverRequest? {
        coverRequest(cover, width: width ?? measuredWidth, scale: displayScale)
    }

    func body(content: Content) -> some View {
        let request = request
        let loader = ArtworkLoader.shared
        let shown = (loadedCover == cover ? image : nil)
            ?? request.flatMap(loader.cachedCover)
            ?? (request == nil ? cover.flatMap(loader.latestCachedCover) : nil)
        // The overlay keeps the box dimensions when a wide or tall cover fills the box.
        content
            .overlay {
                if let shown {
                    CoverArtwork(image: shown)
                } else {
                    placeholder()
                }
            }
            .clipped()
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { newWidth in
                guard width == nil else { return }
                if let shown {
                    image = shown
                    loadedCover = cover
                }
                measuredWidth = newWidth
            }
            .task(id: request) {
                guard let request else { return }
                guard let loaded = await loader.cover(request), !Task.isCancelled else { return }
                image = loaded
                loadedCover = request.cover
            }
    }
}

struct CoverArtwork: View {
    let image: UIImage

    var body: some View {
        if (image.images?.count ?? 0) >= 2 {
            MotionArtwork(image: image)
        } else {
            Image(uiImage: image).resizable().scaledToFill()
        }
    }
}

private struct MotionArtwork: View {
    let image: UIImage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var visible = false

    var body: some View {
        let animates = ArtworkMotion.animates(frameCount: image.images?.count ?? 0,
                                              reduceMotion: reduceMotion, lowPower: lowPower)
        AnimatedArtwork(image: image, animates: visible && animates)
            .onAppear { visible = true }
            .onDisappear { visible = false }
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)
                .receive(on: RunLoop.main)) { _ in
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }
}

/// Shows an animated image in a `UIImageView`, because SwiftUI `Image` does not animate it.
/// ADR 0055 item 16. The view fills and clips like the still image.
struct AnimatedArtwork: UIViewRepresentable {
    let image: UIImage
    let animates: Bool

    /// Exposes the image to XCTest only when the app uses an animated cover fixture.
    static let exposesTestIdentifier: Bool = {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return UITestLaunchData.isRequested(arguments)
            && (arguments.contains(UITestLaunchData.animatedCoverArgument)
                || arguments.contains(UITestLaunchData.animatedCopyArgument))
        #else
        return false
        #endif
    }()

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        view.accessibilityIdentifier = "animatedArtwork"
        if Self.exposesTestIdentifier {
            view.isAccessibilityElement = true
            view.accessibilityTraits = .image
            view.accessibilityLabel = appText("Animated artwork")
        }
        return view
    }

    /// Keeps the image and whether it animates to prevent animation restarts.
    final class Coordinator {
        var shownImage: UIImage?
        var animates = false
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    /// The view plays the frames with `animationImages`. It puts only the first frame in `image`.
    /// UIKit makes the frames again at each change in dimensions when `image` is animated.
    /// On 2026-10-07, a keyboard layout change made one frame nil. UIKit stopped the app.
    /// The method was `-[UIImageView _setImageViewContentsForAnimatedImage:]`.
    func updateUIView(_ uiView: UIImageView, context: Context) {
        let coordinator = context.coordinator
        guard coordinator.shownImage !== image || coordinator.animates != animates else { return }
        coordinator.shownImage = image
        coordinator.animates = animates
        let frames = image.images
        uiView.stopAnimating()
        uiView.image = frames?.first
        uiView.animationImages = animates ? frames : nil
        uiView.animationDuration = image.duration
        uiView.animationRepeatCount = 0
        if animates { uiView.startAnimating() }
        if Self.exposesTestIdentifier {
            uiView.accessibilityValue = uiView.isAnimating ? appText("Playing", context: "animation") : appText("Still", context: "animation")
        }
    }

    static func dismantleUIView(_ uiView: UIImageView, coordinator: Coordinator) {
        uiView.stopAnimating()
        uiView.animationImages = nil
    }
}

/// The Music Index mark of `brand/musicindex-mark-shape.svg` in musicindex-assets, cropped to its box of 735 by 681.
struct MarkShape: Shape {
    /// The width of the box divided by its height.
    static let aspectRatio: CGFloat = 735.0 / 681.0
    /// The site mixes 45 percent of the entity color with its surface color.
    static let entityOpacity = 0.45

    private static let parts: [[(CGFloat, CGFloat)]] = [
        [(132, 274), (177, 274), (249, 304), (249, 841), (132, 841)],
        [(339, 160), (489, 160), (657, 280), (657, 841), (546, 841), (546, 388), (456, 331), (456, 841), (339, 841)],
        [(867, 250), (867, 790), (759, 841), (750, 841), (750, 304), (858, 250)]
    ]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for part in Self.parts {
            let points = part.map { x, y in
                CGPoint(x: rect.minX + (x - 132) / 735 * rect.width, y: rect.minY + (y - 160) / 681 * rect.height)
            }
            path.addLines(points)
            path.closeSubpath()
        }
        return path
    }
}
#endif
