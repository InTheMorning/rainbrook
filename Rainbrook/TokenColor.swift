#if os(iOS)
import SwiftUI
import UIKit
#if SWIFT_PACKAGE
import RainbrookCore
#endif

/// A SwiftUI color from one token of `tokens.json`. The color follows the dark or the light
/// appearance of the screen.
extension Color {
    init(token: ColorTokens.Pair) {
        self.init(uiColor: UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? token.dark : token.light
            guard let parts = ColorTokens.components(value) else { return .label }
            return UIColor(red: parts.red, green: parts.green, blue: parts.blue, alpha: parts.alpha)
        })
    }

    /// The text color of an error.
    static let danger = Color(token: ColorTokens.danger)
}
#endif
