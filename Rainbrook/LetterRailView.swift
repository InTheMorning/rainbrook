#if os(iOS)
import SwiftUI
import RainbrookCore

struct LetterRailView: View {
    static let width: CGFloat = 28
    @Binding var rail: LetterRail
    let jump: (String) -> Void
    @State private var dragging: String?
    @State private var pending: Task<Void, Never>?
    @State private var feedback = 0

    var body: some View {
        GeometryReader { geometry in
            let letters = LetterRail.shown(limit: Int(geometry.size.height / 14))
            let marked = LetterRail.marked(dragging ?? rail.visible, in: letters)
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
                        let letter = LetterRail.letter(at: value.location.y / max(1, geometry.size.height))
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
            let offset: Int
            switch direction {
            case .increment: offset = 1
            case .decrement: offset = -1
            @unknown default: return
            }
            choose(LetterRail.step(from: rail.value, by: offset), delayed: false)
        }
        .sensoryFeedback(.selection, trigger: feedback)
        .onDisappear { pending?.cancel() }
    }

    private func choose(_ letter: String, delayed: Bool) {
        pending?.cancel()
        rail.choose(letter)
        feedback &+= 1
        if delayed {
            pending = Task { @MainActor in
                do { try await Task.sleep(for: .milliseconds(120)) }
                catch { return }
                guard !Task.isCancelled else { return }
                jump(letter)
            }
        } else {
            jump(letter)
        }
    }
}
#endif
