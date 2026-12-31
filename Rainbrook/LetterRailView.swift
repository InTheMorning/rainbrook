#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

struct LetterRailView: View {
    static let width: CGFloat = 28
    @Binding var rail: LetterRail
    /// The list shows Z to A, so the rail starts with Z.
    let reverse: Bool
    let jump: (String) -> Void
    @State private var dragging: String?
    @State private var pending: Task<Void, Never>?
    @State private var feedback = 0

    var body: some View {
        GeometryReader { geometry in
            let positions = UInt32(max(0, geometry.size.height / 14))
            let letters = railLetters(positions: positions, reverse: reverse)
            let marked = (dragging ?? rail.marked).flatMap { railMarkedLetter(letter: $0, positions: positions, reverse: reverse) }
            VStack(spacing: 0) {
                ForEach(letters, id: \.self) { letter in
                    Text(letter)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(marked == letter ? Color.white : Color.accentColor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background {
                            if marked == letter {
                                Capsule().fill(Color.accentColor)
                            }
                        }
                }
            }
            .frame(width: Self.width, height: geometry.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let letter = railLetterAt(fraction: value.location.y / max(1, geometry.size.height), reverse: reverse)
                        guard dragging != letter else { return }
                        dragging = letter
                        choose(letter, delayed: true)
                    }
                    .onEnded { _ in dragging = nil }
            )
        }
        .frame(width: Self.width)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Letter")
        .accessibilityValue(LetterRail.spoken(rail.value))
        .accessibilityAdjustableAction { direction in
            let offset: Int32
            switch direction {
            case .increment: offset = 1
            case .decrement: offset = -1
            @unknown default: return
            }
            choose(railLetterStep(letter: rail.value, offset: offset, reverse: reverse), delayed: false)
        }
        .sensoryFeedback(.selection, trigger: feedback)
        .onDisappear {
            dragging = nil
            guard let pending else { return }
            pending.cancel()
            self.pending = nil
            rail.cancelChoice()
        }
    }

    private func choose(_ letter: String, delayed: Bool) {
        pending?.cancel()
        pending = nil
        rail.choose(letter)
        feedback &+= 1
        if delayed {
            pending = Task { @MainActor in
                do { try await Task.sleep(for: .milliseconds(120)) }
                catch { return }
                guard !Task.isCancelled else { return }
                pending = nil
                jump(letter)
            }
        } else {
            jump(letter)
        }
    }
}
#endif
