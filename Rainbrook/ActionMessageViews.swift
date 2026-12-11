#if os(iOS)
import SwiftUI
import RainbrookCore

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
        // The tap gesture operates only while a message shows. A tap gesture on a List stops a single tap from
        // opening a NavigationLink row: the row then opens only after a long press (operator report, 2026-12-06).
        // The mask keeps the identity of the content, so the List keeps its scroll position.
        content
            .simultaneousGesture(TapGesture().onEnded {
                // ADR 0048 item 64: the new message stays after its own tap.
                if value == captured { value = nil }
            }, including: value == nil ? .subviews : .all)
            .onDisappear { value = nil }
    }
}

extension View {
    func clearsActionMessage<Value: Equatable>(_ value: Binding<Value?>) -> some View {
        modifier(ClearActionMessage(value: value))
    }
}

private struct CommitDownloadDeletions: ViewModifier {
    let message: ActionMessage?
    @ObservedObject var downloads: DownloadModel

    func body(content: Content) -> some View {
        content
            .onChange(of: message) { old, _ in
                if let old { downloads.commit(old) }
            }
            .onDisappear {
                if let message { downloads.commit(message) }
            }
    }
}

extension View {
    func commitsDownloadDeletions(_ message: ActionMessage?, downloads: DownloadModel) -> some View {
        modifier(CommitDownloadDeletions(message: message, downloads: downloads))
    }
}

@MainActor
func undoAction(_ message: ActionMessage, library: LibraryModel, player: RadioPlayer,
                playlists: PersonalPlaylistsModel, downloads: DownloadModel = .shared) {
    switch message.undo {
    case .playlists(let before, _): playlists.restore(before)
    case .library(let before):
        library.restore(before)
        downloads.keep(message)
    case .queue(let ids): player.removeUpNext(ids: ids)
    case .download(let before, let guids):
        library.restore(before)
        downloads.cancelAndDelete(guids)
    case .keepDownloads: downloads.keep(message)
    }
}

private struct LibraryRowActionsKey: EnvironmentKey {
    static let defaultValue: LibraryRowActions? = nil
}

extension EnvironmentValues {
    var libraryRowActions: LibraryRowActions? {
        get { self[LibraryRowActionsKey.self] }
        set { self[LibraryRowActionsKey.self] = newValue }
    }
}

private struct LibraryRowActionMessages: ViewModifier {
    @StateObject private var actions: LibraryRowActions

    init(player: RadioPlayer) { _actions = StateObject(wrappedValue: LibraryRowActions(player: player)) }

    func body(content: Content) -> some View {
        content
            .environment(\.libraryRowActions, actions)
            .clearsActionMessage($actions.result)
            .commitsDownloadDeletions(actions.result?.message, downloads: .shared)
            .sheet(item: $actions.playlistItem) { item in
                AddToPlaylistSheet(tracks: item.tracks, anchorID: item.anchorID) {
                    actions.show($0, anchorID: item.anchorID)
                }
            }
            .onDisappear { actions.cancel() }
    }
}

private struct LibraryRowMessage: ViewModifier {
    @Environment(\.libraryRowActions) private var actions
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    let anchorID: String

    func body(content: Content) -> some View {
        if let actions { observed(content: content, actions: actions) }
        else { content }
    }

    private func observed(content: Content, actions: LibraryRowActions) -> some View {
        LibraryRowMessageContent(actions: actions, library: library, downloads: downloads, playlists: playlists,
                                 anchorID: anchorID, content: content)
    }
}

private struct LibraryRowMessageContent<Content: View>: View {
    @ObservedObject var actions: LibraryRowActions
    @ObservedObject var library: LibraryModel
    @ObservedObject var downloads: DownloadModel
    let playlists: PersonalPlaylistsModel
    let anchorID: String
    let content: Content

    var body: some View {
        if let result = actions.result, result.anchorID == anchorID {
            ActionMessageRow(text: result.text, undo: result.message.map { message in
                {
                    undoAction(message, library: library, player: actions.player, playlists: playlists, downloads: downloads)
                    actions.result = nil
                }
            })
        } else { content }
    }
}

extension View {
    func libraryRowActionMessages(player: RadioPlayer) -> some View {
        modifier(LibraryRowActionMessages(player: player))
    }
    func libraryRowMessage(anchorID: String) -> some View { modifier(LibraryRowMessage(anchorID: anchorID)) }
}

#endif
