#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

struct LiveBellButton: View {
    let feedGuid: String
    let title: String
    let group: MediumGroup

    @EnvironmentObject private var undoCenter: UndoCenter
    @ScaledMetric(relativeTo: .body) private var glyphSize = 20.0
    @State private var changing = false
    private let model = PushDriver.shared.model

    var body: some View {
        if let on = model.bell(feedGuid: feedGuid) {
            Button { change(to: !on) } label: {
                Image(systemName: on ? "bell.fill" : "bell")
                    .font(.system(size: glyphSize))
                    .foregroundStyle(on ? Color.accentColor : Color.secondary)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityRepresentation {
                Toggle(pushBellLabel(title: title, language: appLanguage), isOn: Binding(get: { on }, set: change))
            }
        }
    }

    private func change(to on: Bool) {
        guard !changing, let before = model.bell(feedGuid: feedGuid), before != on else { return }
        changing = true
        Task {
            defer { changing = false }
            if await model.setBell(feedGuid: feedGuid, on: on, group: group, title: title),
               on, model.bell(feedGuid: feedGuid) == true {
                undoCenter.bellOn(feedGuid: feedGuid, title: title, group: group)
            }
        }
    }
}
#endif
