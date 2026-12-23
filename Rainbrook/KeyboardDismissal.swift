#if os(iOS)
import SwiftUI
import UIKit

/// ADR 0043 item 5: the role of a view that applies the keyboard modifier.
enum KeyboardDismissalPlace {
    /// A screen contains the scroll view and the keyboard toolbar.
    case screen
    /// A part uses the keyboard toolbar of its screen.
    case part
}

extension View {
    /// ADR 0043 items 1, 2 and 5: a screen closes the keyboard with a scroll or Done.
    @MainActor
    @ViewBuilder
    func keyboardDismissal(_ place: KeyboardDismissalPlace = .screen) -> some View {
        switch place {
        case .screen:
            self
                .scrollDismissesKeyboard(.interactively)
                .background(ScrollPositionKeeper())
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") {
                            UIApplication.shared.sendAction(
                                #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil
                            )
                        }
                    }
                }
        case .part:
            self
        }
    }
}

/// Keeps the scroll position of a screen while its keyboard closes. During that animation, SwiftUI gives the List its
/// full height some frames before its bottom inset. UIKit then moves a List at its end to an end without the inset,
/// and the last row stays behind the mini player and the tab bar.
private struct ScrollPositionKeeper: UIViewRepresentable {
    func makeUIView(context: Context) -> KeeperView { KeeperView() }
    func updateUIView(_ view: KeeperView, context: Context) {}

    final class KeeperView: UIView {
        private var held: [UIScrollView] = []
        private var extraInset: CGFloat = 0
        private var settling: Task<Void, Never>?

        init() {
            super.init(frame: .zero)
            isUserInteractionEnabled = false
            let center = NotificationCenter.default
            center.addObserver(self, selector: #selector(keyboardWillShow),
                               name: UIResponder.keyboardWillShowNotification, object: nil)
            center.addObserver(self, selector: #selector(keyboardWillHide),
                               name: UIResponder.keyboardWillHideNotification, object: nil)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { nil }

        @objc private func keyboardWillShow() { endHold() }

        /// The extra inset is the keyboard height, because the usual inset of the screen is not known here.
        @objc private func keyboardWillHide(_ note: Notification) {
            guard window != nil, held.isEmpty,
                  let keyboard = note.userInfo?[UIResponder.keyboardFrameBeginUserInfoKey] as? CGRect else { return }
            extraInset = keyboard.height
            // A scroll that closes the keyboard has its own end.
            held = scrollViews.filter { !$0.isTracking && !$0.isDecelerating }
            for view in held { view.contentInset.bottom += extraInset }
            settling = Task { [weak self] in await self?.endHoldWhenSettled() }
        }

        /// The insets change also after `keyboardDidHideNotification`, so the hold ends when the layout is stable.
        private func endHoldWhenSettled() async {
            var last: [CGFloat] = []
            var equalChecks = 0
            while equalChecks < 5 {
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return }
                let layout = held.flatMap { [$0.bounds.height, $0.safeAreaInsets.bottom] }
                equalChecks = layout == last ? equalChecks + 1 : 0
                last = layout
            }
            endHold()
        }

        private func endHold() {
            settling?.cancel()
            settling = nil
            let views = held
            held = []
            for view in views {
                view.contentInset.bottom -= extraInset
                guard !view.isTracking, !view.isDecelerating else { continue }
                let inset = view.adjustedContentInset
                let end = max(-inset.top, view.contentSize.height + inset.bottom - view.bounds.height)
                if view.contentOffset.y > end {
                    view.setContentOffset(CGPoint(x: view.contentOffset.x, y: end), animated: true)
                }
            }
        }

        private var scrollViews: [UIScrollView] {
            var responder: UIResponder? = self
            while let current = responder, !(current is UIViewController) { responder = current.next }
            guard let screen = (responder as? UIViewController)?.view else { return [] }
            return Self.scrollViews(in: screen)
        }

        private static func scrollViews(in view: UIView) -> [UIScrollView] {
            if let scrollView = view as? UIScrollView { return view is UITextView ? [] : [scrollView] }
            return view.subviews.flatMap(scrollViews)
        }
    }
}
#endif
