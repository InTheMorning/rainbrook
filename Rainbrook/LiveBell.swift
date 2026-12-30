#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

struct LiveBellButton: View {
    let feedGuid: String
    let title: String
    let group: MediumGroup

    @ScaledMetric(relativeTo: .body) private var glyphSize = 20.0
    @State private var changing = false
    private let model = PushDriver.shared.model

    var body: some View {
        if let on = model.bell(feedGuid: feedGuid) {
            Button { change(to: !on) } label: {
                Image(systemName: on ? "bell.fill" : "bell")
                    .font(.system(size: glyphSize))
                    .foregroundStyle(on ? Color.accentColor : Color.textMuted)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(pushBellLabel(title: title, language: appLanguage))
            // The values and the trait of a system switch. The accessibility audit measures the text of a Toggle in
            // accessibilityRepresentation, which the screen does not show, and not the bell.
            .accessibilityValue(Text(verbatim: on ? "1" : "0"))
            .accessibilityAddTraits(.isToggle)
        }
    }

    private func change(to on: Bool) {
        guard !changing, let before = model.bell(feedGuid: feedGuid), before != on else { return }
        changing = true
        Task {
            defer { changing = false }
            await model.setBell(feedGuid: feedGuid, on: on, group: group, title: title)
        }
    }
}
#endif
