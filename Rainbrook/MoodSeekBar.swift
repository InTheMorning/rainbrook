#if os(iOS)
import MusicIndexFFI
import SwiftUI
import RainbrookCore

/// musicindex ADR 0176 R-SEEKZOOM-1: the touch on the seek bar of the player screen. The bar and the lens read it.
@MainActor @Observable
final class SeekPressModel {
    private(set) var press: SeekPress?
    /// The bar in global coordinates, for the place of the lens.
    var barFrame = CGRect.zero
    @ObservationIgnored private let vibration = UIImpactFeedbackGenerator(style: .medium)

    fileprivate func begin(at point: CGPoint, in bounds: CGRect, duration: Double) -> Bool {
        let halfHeight = MoodSeekBar.height / 2
        press = SeekPress(x: point.x, width: bounds.width, bar: bounds.midY - halfHeight...bounds.midY + halfHeight,
                          duration: duration)
        guard press != nil else { return false }
        vibration.prepare()
        return true
    }

    fileprivate func move(to point: CGPoint, playback: Double) {
        let hadLens = press?.lens != nil
        press?.move(x: point.x, y: point.y, playback: playback)
        if !hadLens, press?.lens != nil { vibration.impactOccurred() }
    }

    /// Ends the touch and gives the position of a release. Nil gives no seek.
    fileprivate func end() -> Double? {
        defer { press = nil }
        return press?.releasePosition
    }

    fileprivate func cancel() { press = nil }
}

/// musicindex ADR 0176 R-MOODBAR-2: the seek bar of a track on the player screen.
struct MoodSeekBar: View {
    let model: SeekPressModel
    let moodbar: MoodbarModel
    let look: SeekBarLook
    let position: Double
    let duration: Double
    let onSeek: (Double) -> Void

    fileprivate static let height: CGFloat = 28
    private static let cursorSize = CGSize(width: 18, height: 40)

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let shown = model.press?.releasePosition ?? position
            switch look {
            case .colors:
                MoodBarFill(images: moodbar.images, range: 0...duration, duration: duration, split: shown)
                    .frame(height: Self.height)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .frame(maxHeight: .infinity)
            case .plain:
                // The slider of a station. `SeekTouchArea` takes the touch, so the lens stays available.
                Slider(value: .constant(min(max(shown, 0), duration)), in: 0...duration)
                    .frame(maxHeight: .infinity)
                    .allowsHitTesting(false)
            }
            if let frame = model.press?.lens?.frame {
                LensFrame()
                    .frame(width: max(4, size.width * (frame.upperBound - frame.lowerBound)), height: Self.height + 6)
                    .position(x: size.width * (frame.lowerBound + frame.upperBound) / 2, y: size.height / 2)
            }
            if look == .colors {
                SeekCursor(cornerRadius: 6)
                    .frame(width: Self.cursorSize.width, height: Self.cursorSize.height)
                    .position(x: size.width * min(max(shown / duration, 0), 1), y: size.height / 2)
            }
        }
        .frame(height: PlayerLayout.touchHeight)
        .overlay {
            SeekTouchArea(model: model, position: position, duration: duration, onSeek: onSeek)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { model.barFrame = $0 }
        .onDisappear { model.cancel() }
    }
}

/// The colors of a part of the track. The parts with no colors are gray (R-MOODBAR-3 item 1).
private struct MoodBarFill: View {
    let images: MoodbarImages?
    let range: ClosedRange<Double>
    let duration: Double
    /// The part before this position is at full strength.
    let split: Double

    /// R-MOODBAR-2 item 1.
    private static let laterStrength = 0.42

    var body: some View {
        Canvas { context, size in
            let length = range.upperBound - range.lowerBound
            func x(_ seconds: Double) -> CGFloat { size.width * (seconds - range.lowerBound) / length }
            let first = x(max(0, range.lowerBound)), last = x(min(duration, range.upperBound))
            let middle = min(max(x(split), first), last)
            let colors = colorImage
            let parts: [(from: CGFloat, to: CGFloat, gray: UIColor, strength: Double)] = [
                (first, middle, .systemGray, 1), (middle, last, .systemGray3, Self.laterStrength)
            ]
            for part in parts where part.to > part.from {
                let rect = CGRect(x: part.from, y: 0, width: part.to - part.from, height: size.height)
                let place = colors.map {
                    CGRect(x: x($0.start), y: 0, width: x($0.end) - x($0.start), height: size.height)
                }
                context.drawLayer { layer in
                    layer.clip(to: Path(rect))
                    if let colors, let place {
                        layer.draw(colors.image, in: place)
                        // The later part is darker, not transparent. Thus silence does not look like a gray part.
                        layer.blendMode = .sourceAtop
                        layer.fill(Path(rect), with: .color(.black.opacity(1 - part.strength)))
                    }
                    layer.blendMode = .destinationOver
                    layer.fill(Path(rect), with: .color(Color(uiColor: part.gray)))
                }
            }
        }
        .accessibilityHidden(true)
    }

    /// The image of the shown part and its times in seconds. A part of the track uses the image with all steps.
    private var colorImage: (image: Image, start: Double, end: Double)? {
        guard let images else { return nil }
        if range.lowerBound <= 0, range.upperBound >= duration {
            return (Self.image(images.bar), 0, images.seconds)
        }
        let step = MoodbarColors.stepSeconds
        let start = max(0, Int((range.lowerBound / step).rounded(.down)))
        let end = min(images.steps.width, Int((range.upperBound / step).rounded(.up)))
        guard start < end,
              let part = images.steps.cropping(to: CGRect(x: start, y: 0, width: end - start, height: 1)) else { return nil }
        return (Self.image(part), Double(start) * step, Double(end) * step)
    }

    private static func image(_ image: CGImage) -> Image {
        Image(decorative: image, scale: 1).interpolation(.none)
    }
}

/// The glass rectangle with a line at the position. The dark edge of the line keeps it visible on each color.
private struct SeekCursor: View {
    let cornerRadius: CGFloat
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius)
        glass(shape)
            .overlay { shape.strokeBorder(.white.opacity(0.55), lineWidth: 1) }
            .overlay {
                Capsule()
                    .fill(.white)
                    .frame(width: 1.5)
                    .background { Capsule().fill(.black.opacity(0.45)).padding(-1) }
                    .padding(.vertical, 4)
            }
            .shadow(color: .black.opacity(0.3), radius: 3, y: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func glass(_ shape: RoundedRectangle) -> some View {
        if reduceTransparency {
            shape.fill(Color(white: 0.35))
        } else if #available(iOS 26, *) {
            Color.clear.glassEffect(.clear, in: shape)
        } else {
            shape.fill(.ultraThinMaterial)
        }
    }
}

/// The frame that shows the window of the lens on the bar.
private struct LensFrame: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 7)
            .strokeBorder(.primary, lineWidth: 2)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// The lens above the seek bar. It covers the full player screen, also the navigation bar, and it takes no touch
/// (R-SEEKZOOM-1 items 5 and 6).
struct SeekLensOverlay: View {
    let model: SeekPressModel
    let moodbar: MoodbarModel
    @AppStorage(SeekBarLook.key) private var look = SeekBarLook.initial
    /// The line of the times below the bar. It does not become dim.
    @ScaledMetric(relativeTo: .footnote) private var timesHeight = 28.0
    private static let sideSpace: CGFloat = 12
    private static let gap: CGFloat = 14
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geometry in
            let origin = geometry.frame(in: .global).origin
            let bar = model.barFrame.offsetBy(dx: -origin.x, dy: -origin.y)
            let lens = model.press?.lens
            ZStack(alignment: .topLeading) {
                if let lens {
                    Color(uiColor: .systemBackground).opacity(0.7)
                        .mask {
                            Rectangle().overlay(alignment: .topLeading) {
                                Rectangle()
                                    .frame(width: bar.width + 2 * Self.sideSpace, height: bar.height + timesHeight)
                                    .offset(x: bar.minX - Self.sideSpace, y: bar.minY)
                                    .blendMode(.destinationOut)
                            }
                            .compositingGroup()
                        }
                        .transition(.opacity)
                    let width = bar.width + 2 * Self.sideSpace
                    let tail = bar.width * min(max(lens.position / lens.duration, 0), 1) + Self.sideSpace
                    SeekLensPanel(lens: lens, images: look == .colors ? moodbar.images : nil,
                                  tail: min(max(tail, SeekLensPanel.tailInset), width - SeekLensPanel.tailInset))
                        .frame(width: width)
                        // The panel has a maximum height, so it stays below the top edge of the screen.
                        .frame(height: max(0, bar.minY - Self.gap), alignment: .bottom)
                        .offset(x: bar.minX - Self.sideSpace)
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .offset(y: 8)))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: lens == nil)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct SeekLensPanel: View {
    let lens: SeekLens
    let images: MoodbarImages?
    /// The distance of the tail from the leading edge.
    let tail: CGFloat
    private static let padding: CGFloat = 12
    private static let cornerRadius: CGFloat = 16
    private static let tailSize = CGSize(width: 20, height: 10)
    /// The tail stays off the round corners.
    static let tailInset = cornerRadius + tailSize.width / 2

    var body: some View {
        let separator = appLocale.decimalSeparator ?? "."
        VStack(spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: lens.timeText(decimalSeparator: separator))
                    .font(.title.weight(.semibold).monospacedDigit())
                Text(verbatim: lens.changeText(decimalSeparator: separator))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.textMuted)
            }
            .lineLimit(1)
            MoodBarFill(images: images, range: lens.window, duration: lens.duration, split: lens.position)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .padding(.vertical, 6)
                .overlay { SeekCursor(cornerRadius: 7).frame(width: 22) }
                .frame(minHeight: 32, maxHeight: 76)
            marks
        }
        .padding(.horizontal, Self.padding)
        .padding(.top, 10)
        .padding(.bottom, 8)
        // A larger text does not fit above the bar.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .background {
            RoundedRectangle(cornerRadius: Self.cornerRadius)
                .fill(Color(uiColor: .secondarySystemBackground))
                .overlay(alignment: .bottomLeading) {
                    LensTail()
                        .fill(Color(uiColor: .secondarySystemBackground))
                        .frame(width: Self.tailSize.width, height: Self.tailSize.height)
                        .offset(x: tail - Self.tailSize.width / 2, y: Self.tailSize.height)
                }
                .compositingGroup()
                .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
        }
    }

    /// The hidden text gives the row its height. A mark too near an edge does not show.
    private var marks: some View {
        Text(verbatim: "0:00")
            .hidden()
            .frame(maxWidth: .infinity)
            .overlay {
                GeometryReader { geometry in
                    ForEach(lens.marks.filter { (0.05...0.95).contains($0.fraction) }, id: \.text) { mark in
                        Text(verbatim: mark.text)
                            .fixedSize()
                            .position(x: geometry.size.width * mark.fraction, y: geometry.size.height / 2)
                    }
                }
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.textMuted)
    }
}

private struct LensTail: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: rect.origin)
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// A UIKit control, because a SwiftUI drag gesture does not report a touch that the system cancels (R-SEEKZOOM-1
/// item 4).
private struct SeekTouchArea: UIViewRepresentable {
    let model: SeekPressModel
    /// The playback position.
    let position: Double
    let duration: Double
    let onSeek: (Double) -> Void

    func makeUIView(context: Context) -> SeekTouchControl { SeekTouchControl() }

    func updateUIView(_ view: SeekTouchControl, context: Context) {
        view.begin = { model.begin(at: $0, in: $1, duration: duration) }
        view.move = { model.move(to: $0, playback: position) }
        view.release = { if let position = model.end() { onSeek(position) } }
        view.cancel = { model.cancel() }
    }
}

private final class SeekTouchControl: UIControl {
    var begin: (CGPoint, CGRect) -> Bool = { _, _ in false }
    var move: (CGPoint) -> Void = { _ in }
    var release: () -> Void = {}
    var cancel: () -> Void = {}

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        begin(touch.location(in: self), bounds)
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        move(touch.location(in: self))
        return true
    }

    override func endTracking(_ touch: UITouch?, with event: UIEvent?) {
        guard let touch else { return cancel() }
        move(touch.location(in: self))
        release()
    }

    override func cancelTracking(with event: UIEvent?) { cancel() }

    /// A drag that starts on the bar does not move the sheet of the player. `UISlider` has the same behavior.
    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        !(recognizer is UIPanGestureRecognizer)
    }
}
#endif
