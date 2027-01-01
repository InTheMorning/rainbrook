#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// ADR 0035 §The player screen items 5 and 6: the live dot with the words Live now.
/// The color is never the only sign, and the dot does not pulse.
struct LiveDot: View {
    var text: String?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack {
            Circle()
                .fill(dotColor)
                .frame(width: LiveDotStyle.sizePoints, height: LiveDotStyle.sizePoints)
                .accessibilityHidden(true)

            Text(text ?? stationLiveNowText(language: appLanguage))
                .foregroundStyle(.primary)
        }
        .accessibilityElement(children: .combine)
    }

    private var dotColor: Color {
        let hex = colorScheme == .dark ? LiveDotStyle.darkHex : LiveDotStyle.lightHex
        guard let rgb = LiveDotStyle.rgb(hex) else { return .primary }
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}
#endif
