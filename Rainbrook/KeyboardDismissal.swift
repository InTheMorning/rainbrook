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
#endif
