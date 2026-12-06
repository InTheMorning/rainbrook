#if os(iOS)
import SwiftUI
#if SWIFT_PACKAGE
import RainbrookCore
#endif

struct ActionMessageRow: View {
    let text: String
    var undo: (() -> Void)?

    var body: some View {
        HStack {
            Text(text)
            Spacer(minLength: 0)
            if let undo {
                Button("Undo", action: undo)
                    .buttonStyle(.borderless)
                    .frame(minHeight: 44)
            }
        }
        .onAppear { AccessibilityNotification.Announcement(text).post() }
        .onChange(of: text) { _, value in AccessibilityNotification.Announcement(value).post() }
    }
}

private struct ClearActionMessage<Value: Equatable>: ViewModifier {
    @Binding var value: Value?

    func body(content: Content) -> some View {
        let captured = value
        content
            .simultaneousGesture(TapGesture().onEnded {
                // ADR 0040 item 64: the new message stays after its own tap.
                if value == captured { value = nil }
            })
            .onDisappear { value = nil }
    }
}

extension View {
    func clearsActionMessage<Value: Equatable>(_ value: Binding<Value?>) -> some View {
        modifier(ClearActionMessage(value: value))
    }
}

@MainActor
func undoAction(_ message: ActionMessage, library: LibraryModel, player: RadioPlayer) {
    switch message.undo {
    case .library(let before): library.restore(before)
    case .queue(let ids): player.removeUpNext(ids: ids)
    }
}
#endif
