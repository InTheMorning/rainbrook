#if os(iOS)
import SwiftUI
import RainbrookCore

private struct LibraryRowActionsKey: EnvironmentKey {
    static let defaultValue: LibraryRowActions? = nil
}

extension EnvironmentValues {
    var libraryRowActions: LibraryRowActions? {
        get { self[LibraryRowActionsKey.self] }
        set { self[LibraryRowActionsKey.self] = newValue }
    }
}

private struct LibraryRowActionsHost: ViewModifier {
    @StateObject private var actions: LibraryRowActions
    init(player: RadioPlayer) { _actions = StateObject(wrappedValue: LibraryRowActions(player: player)) }
    func body(content: Content) -> some View {
        content.environment(\.libraryRowActions, actions)
            .sheet(item: $actions.playlistItem) { item in
                AddToPlaylistSheet(tracks: item.tracks, selected: item.selected) {}
            }
            .onDisappear { actions.cancel(); actions.failure = nil }
    }
}

private struct LibraryRowFailure: ViewModifier {
    @Environment(\.libraryRowActions) private var actions
    let anchorID: String
    func body(content: Content) -> some View {
        // One container for each row. With the condition at the top, a List makes each of its rows and not only the
        // visible rows.
        HStack(spacing: 0) {
            if let actions { LibraryRowFailureContent(actions: actions, anchorID: anchorID, content: content) }
            else { content }
        }
    }
}

/// The failure of a Library action on a screen with no row. It shows no view when there is no failure.
struct LibraryRowFailureLine: View {
    @Environment(\.libraryRowActions) private var actions
    let anchorID: String
    var body: some View {
        if let actions {
            LibraryRowFailureContent(actions: actions, anchorID: anchorID, content: EmptyView())
                .multilineTextAlignment(.center)
        }
    }
}

private struct LibraryRowFailureContent<Content: View>: View {
    @ObservedObject var actions: LibraryRowActions
    let anchorID: String
    let content: Content
    var body: some View {
        if let failure = actions.failure, failure.anchorID == anchorID {
            Text(failure.text)
                .onAppear { AccessibilityNotification.Announcement(failure.text).post() }
        } else { content }
    }
}

extension View {
    func libraryRowActions(player: RadioPlayer) -> some View { modifier(LibraryRowActionsHost(player: player)) }
    func libraryRowFailure(anchorID: String) -> some View { modifier(LibraryRowFailure(anchorID: anchorID)) }
}
#endif
