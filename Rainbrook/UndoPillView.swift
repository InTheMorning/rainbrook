#if os(iOS)
import SwiftUI
import RainbrookCore
import UIKit
import MusicIndexFFI

struct UndoPillView: View {
    let pill: Pill
    let spoken: String?
    let artwork: EntityCoverArtwork?
    let undo: (UInt64) -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let artwork {
                EntityArtworkView(artwork: artwork, color: ColorTokens.feed, size: 32)
                    .accessibilityHidden(true)
            }
            if !pill.text.isEmpty {
                Text(pill.text)
                    .accessibilityLabel(spoken ?? pill.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let number = pill.undo {
                Button(pill.undoWord ?? appText("Undo")) { undo(number) }
                    .buttonStyle(.borderless)
                    .fixedSize(horizontal: true, vertical: true)
                    .frame(minWidth: 44, minHeight: 44)
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .padding(.horizontal)
        .padding(.vertical, 8)
    }
}

private struct UndoPillHost: ViewModifier {
    @EnvironmentObject private var center: UndoCenter
    @State private var id = UUID()
    let priority: Int

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if center.isFront(id), let pill = center.view.pill {
                    UndoPillView(pill: pill, spoken: center.spoken, artwork: center.artwork(for: pill), undo: center.undo)
                }
            }
            // A sheet resigns the first responder below it, so the front host holds the shake undo.
            .background {
                UndoResponder(manager: center.undoManager, number: center.isFront(id) ? center.view.undo : nil)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
            .onAppear { center.appeared(id, priority: priority) }
            .onDisappear { center.disappeared(id) }
    }
}

extension View {
    func undoPill(priority: Int = 0) -> some View { modifier(UndoPillHost(priority: priority)) }
}
@MainActor
struct UndoResponder: UIViewRepresentable {
    let manager: UndoManager
    let number: UInt64?

    func makeUIView(context: Context) -> UndoResponderView {
        UndoResponderView(manager: manager)
    }

    func updateUIView(_ view: UndoResponderView, context: Context) {
        view.pendingNumber = number
        view.claimFirstResponderIfNeeded()
    }
}

@MainActor
final class UndoResponderView: UIView {
    private let manager: UndoManager
    var pendingNumber: UInt64?
    private var attemptedNumber: UInt64?

    private let noKeyboard = UIView(frame: .zero)

    init(manager: UndoManager) {
        self.manager = manager
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is unavailable") }

    override var canBecomeFirstResponder: Bool { true }
    override var undoManager: UndoManager? { manager }
    /// This view stays first responder for the shake undo (ADR 0058 item 63). Without an input view, iOS opened the
    /// keyboard with the next menu.
    override var inputView: UIView? { noKeyboard }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        claimFirstResponderIfNeeded()
    }

    func claimFirstResponderIfNeeded() {
        guard window != nil else { return }
        guard pendingNumber != attemptedNumber else { return }
        attemptedNumber = pendingNumber
        guard pendingNumber != nil else { return }
        UndoResponderProbe.firstResponder = nil
        UIApplication.shared.sendAction(#selector(UIResponder.captureUndoFirstResponder(_:)),
                                        to: nil, from: nil, for: nil)
        guard UndoResponderProbe.firstResponder == nil else { return }
        becomeFirstResponder()
    }
}

@MainActor
private enum UndoResponderProbe {
    static weak var firstResponder: UIResponder?
}

extension UIResponder {
    @objc fileprivate func captureUndoFirstResponder(_ sender: Any?) {
        guard isFirstResponder else { return }
        UndoResponderProbe.firstResponder = self
    }
}
#endif
