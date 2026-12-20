#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

private struct TrackRowActionsModifier: ViewModifier {
    @EnvironmentObject private var undoCenter: UndoCenter
    let actions: TrackRowActions
    let title: String
    @Binding var isPresented: Bool
    let accessibleMenu: Bool
    let isEnabled: (TrackRowAction) -> Bool
    let perform: (TrackRowAction) -> Void

    func body(content: Content) -> some View {
        content
            .swipeActions(edge: .leading, allowsFullSwipe: actions.leadingFull != nil) {
                buttons(actions.leading)
            }
            .swipeActions(edge: .trailing, allowsFullSwipe: actions.trailingFull != nil) {
                buttons(actions.trailing)
            }
            .confirmationDialog(title, isPresented: $isPresented, titleVisibility: .visible) {
                buttons(actions.menu)
                Button("Cancel", role: .cancel) { undoCenter.action() }
            }
            .contextMenu { buttons(actions.menu) }
            .accessibilityActions {
                if accessibleMenu { buttons(actions.menu) }
            }
    }

    @ViewBuilder
    private func buttons(_ items: [TrackRowItem]) -> some View {
        ForEach(items, id: \.action) { item in
            Button(item.label, role: item.destructive ? .destructive : nil) {
                switch item.action {
                case .playNext, .addToQueue, .removeFromLibrary, .removeDownload, .removeFromPlaylist, .removeFromUpNext:
                    break
                case .addToPlaylist, .copyRssUrl, .addToLibrary, .download:
                    undoCenter.action()
                }
                perform(item.action)
            }
            .tint(item.destructive ? Color(token: ColorTokens.danger) : nil)
            .disabled(!isEnabled(item.action))
        }
    }
}

extension View {
    func trackRowActions(_ actions: TrackRowActions, title: String, isPresented: Binding<Bool>,
                         accessibleMenu: Bool = false,
                         isEnabled: @escaping (TrackRowAction) -> Bool = { _ in true },
                         perform: @escaping (TrackRowAction) -> Void) -> some View {
        modifier(TrackRowActionsModifier(actions: actions, title: title, isPresented: isPresented,
                                         accessibleMenu: accessibleMenu, isEnabled: isEnabled, perform: perform))
    }
}
#endif
