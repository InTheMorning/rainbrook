#if os(iOS)
import SwiftUI
import UIKit
#if SWIFT_PACKAGE
import RainbrookCore
#endif

enum MoreAction {
    case playNext, addToQueue, addToPlaylist, addToLibrary, download, removeDownload, removeFromLibrary
    case deletePlaylist, removeFromPlaylist
}

struct MoreSheet: ViewModifier {
    let title: String
    @Binding var isPresented: Bool
    let canPlay: Bool
    let canAdd: Bool
    let canRemove: Bool
    var canDownload = false
    var canRemoveDownload = false
    var canAddToPlaylist = false
    var canDeletePlaylist = false
    var canRemoveFromPlaylist = false
    var copyURL: String?
    let perform: (MoreAction) -> Void

    func body(content: Content) -> some View {
        content.confirmationDialog(title, isPresented: $isPresented, titleVisibility: .visible) {
            Button("Play Next") { perform(.playNext) }.disabled(!canPlay)
            Button("Add to Queue") { perform(.addToQueue) }.disabled(!canPlay)
            if canAddToPlaylist { Button("Add to Playlist…") { perform(.addToPlaylist) } }
            if let copyURL {
                Button(PrivateFeedText.copyURL) { UIPasteboard.general.string = copyURL }
            }
            if canAdd { Button("Add to Library") { perform(.addToLibrary) } }
            if canDownload { Button("Download") { perform(.download) } }
            if canRemoveDownload { Button("Remove Download") { perform(.removeDownload) } }
            if canRemove {
                Button("Remove from Library", role: .destructive) { perform(.removeFromLibrary) }
            }
            if canDeletePlaylist {
                Button("Delete Playlist", role: .destructive) { perform(.deletePlaylist) }
            }
            if canRemoveFromPlaylist {
                Button("Remove from Playlist", role: .destructive) { perform(.removeFromPlaylist) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

struct MoreButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("More", systemImage: "ellipsis").labelStyle(.iconOnly).frame(width: 44, height: 44)
        }
        .buttonStyle(.borderless)
    }
}

@MainActor
func queueActionMessage(
    _ action: MoreAction, items: [QueueItem], titles: [String], anchorID: String?, player: RadioPlayer
) -> ActionMessage? {
    guard !items.isEmpty else { return nil }
    let inserted = items.map { $0.withNewID() }
    let name = ActionMessageText.name(titles: titles, unit: .track)
    let text: String
    switch action {
    case .playNext:
        player.playNext(inserted)
        text = ActionMessageText.playNext(name, count: inserted.count)
    case .addToQueue:
        player.addToQueue(inserted)
        text = ActionMessageText.addedToQueue(name, count: inserted.count)
    default: return nil
    }
    return ActionMessage(anchorID: anchorID, text: text, undo: .queue(ids: Set(inserted.map(\.id))))
}
#endif
