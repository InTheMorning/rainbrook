#if os(iOS)
import SwiftUI
import UIKit
import RainbrookCore

/// A SwiftUI color from one token of `tokens.json`. The color follows the dark or the light
/// appearance of the screen.
extension Color {
    /// `alphaStep` adds to the alpha of the token, for a state tint (musicindex ADR 0131 R-ACT-14 item 2).
    init(token: ColorTokens.Pair, alphaStep: Double = 0) {
        self.init(uiColor: UIColor { traits in
            let value = traits.userInterfaceStyle == .dark ? token.dark : token.light
            guard let parts = ColorTokens.components(value) else { return .label }
            return UIColor(red: parts.red, green: parts.green, blue: parts.blue,
                           alpha: min(1, parts.alpha + alphaStep))
        })
    }

    /// The label color of a Filled button on the accent (musicindex ADR 0042 R-ACT-4).
    static let onAccent = Color(token: ColorTokens.onAccent)

    /// The label and icon color of a tinted button (musicindex ADR 0130 R-ACT-13).
    static let accentOnTint = Color(token: ColorTokens.accentOnTint)

    /// The text color of an error.
    static let danger = Color(token: ColorTokens.danger)

    /// The text color of a warning.
    static let warning = Color(token: ColorTokens.warning)
}

extension ColorTokens.TintedButtonLook.Plate {
    /// The system color of a row follows also the higher contrast setting, so the plate does not show at rest.
    var color: Color {
        switch self {
        case .header: Color(token: ColorTokens.background)
        case .groupedRow: Color(uiColor: .secondarySystemGroupedBackground)
        case .plainRow: Color(uiColor: .systemBackground)
        }
    }
}

extension EnvironmentValues {
    /// The look of each tinted button in this view. `PageHeaderView` sets `.glowHeader` for its actions, and
    /// `FollowableRow` sets the look of its row.
    @Entry var tintedButtonLook = ColorTokens.TintedButtonLook.plain
}

/// A tinted button of musicindex ADR 0042 R-ACT-4: the label and the icon in `accentOnTint` on a capsule of
/// `accentTint` (musicindex ADR 0130 R-ACT-13). The system bordered fill is darker than `accentTint`, and the light
/// Follow label had 4.45:1 on it (agent screenshot, 2026-12-09). `ColorTokens.TintedButtonLook` gives the tint
/// plate and the state look (musicindex ADR 0131 R-ACT-14).
struct TintedButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.tintedButtonLook) private var look

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .foregroundStyle(Color.accentOnTint)
            .opacity(look.labelOpacity(enabled: isEnabled, pressed: pressed))
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background {
                ZStack {
                    if let plate = look.plate { Capsule().fill(plate.color) }
                    Capsule().fill(Color(token: ColorTokens.accentTint,
                                         alphaStep: pressed ? ColorTokens.TintedButtonLook.stateAlphaStep : 0))
                }
                .opacity(isEnabled ? 1 : 0.4)
            }
            .contentShape(Capsule())
    }
}

/// The plate of `tintedButtonLook` in a circle below a round `.bordered` button. The system fill is translucent, and
/// the gray Library icon had 2.99:1 on it above a red glow (agent screenshot, 2026-12-23). An icon needs 3:1
/// (musicindex ADR 0130 §Terms).
private struct RoundButtonPlate: ViewModifier {
    @Environment(\.tintedButtonLook) private var look

    func body(content: Content) -> some View {
        content.background {
            if let plate = look.plate { Circle().fill(plate.color) }
        }
    }
}

extension View {
    func roundButtonPlate() -> some View { modifier(RoundButtonPlate()) }
}

extension ButtonStyle where Self == TintedButtonStyle {
    static var tinted: TintedButtonStyle { TintedButtonStyle() }
}
#endif
