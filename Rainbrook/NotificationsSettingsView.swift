#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

struct NotificationsSettingsView: View {
    private let model = PushDriver.shared.model

    var body: some View {
        Form {
            Section {
                NotificationToggle(title: appText("My stations"), on: model.view.stationsOn, change: model.setStations)
                    .accessibilityIdentifier("notificationsStations")
                    .disabled(!model.view.nodeHasPush)
                NotificationToggle(title: appText("Artists I follow"), on: model.view.artistsOn, change: model.setArtists)
                    .accessibilityIdentifier("notificationsArtists")
                    .disabled(!model.view.nodeHasPush)
            } header: {
                if !model.view.nodeHasPush {
                    Text("This node sends no notifications.")
                        .font(.body)
                        .foregroundStyle(Color.primary)
                        .textCase(nil)
                }
            } footer: {
                if model.view.bells.isEmpty { explanation }
            }
            if !model.view.bells.isEmpty {
                Section {
                    ForEach(model.view.bells, id: \.feedGuid) { bell in
                        HStack {
                            Text(verbatim: bell.title)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            // The padding makes the target 44 points high. The row keeps its height.
                            Button { remove(bell) } label: {
                                Text("Remove").padding(.vertical, 12).contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .padding(.vertical, -12)
                            .accessibilityLabel(pushBellRemoveLabel(title: bell.title, language: appLanguage))
                            .accessibilityIdentifier("notificationsBell-\(bell.feedGuid)")
                        }
                    }
                } header: {
                    Text("Shows with the bell on").foregroundStyle(.textMuted)
                } footer: {
                    explanation
                }
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var explanation: some View {
        Text("Rainbrook sends a notification when a show goes live. The node keeps an address of this phone and the shows that you select. When you turn all of them off, the node deletes them.")
            .foregroundStyle(.textMuted)
    }

    private func remove(_ bell: PushBell) {
        Task { await model.removeBell(feedGuid: bell.feedGuid) }
    }
}

private struct NotificationToggle: View {
    let title: String
    let on: Bool
    let change: (Bool) async -> Bool
    @State private var requested: Bool?

    var body: some View {
        Toggle(title, isOn: Binding(get: { requested ?? on }, set: set))
    }

    /// A tap during a change sets the next value. After a refused permission, the toggle shows the model value again.
    private func set(_ value: Bool) {
        let isRunning = requested != nil
        requested = value
        guard !isRunning else { return }
        Task {
            var sent: Bool?
            while let next = requested, next != sent {
                sent = next
                guard await change(next) else { break }
            }
            requested = nil
        }
    }
}
#endif
