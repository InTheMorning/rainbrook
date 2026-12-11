#if os(iOS)
import SwiftUI
import UIKit
import RainbrookCore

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

/// ADR 0044 item 45: the **More** sheet of a row with an item of the Library.
private struct LibraryItemMoreSheet: ViewModifier {
    @EnvironmentObject private var downloads: DownloadModel
    let item: LibraryMoreItem?
    @Binding var isPresented: Bool
    let perform: (MoreAction) -> Void

    func body(content: Content) -> some View {
        let tracks = item?.tracks ?? []
        content.modifier(MoreSheet(
            title: item?.title ?? "", isPresented: $isPresented, canPlay: !tracks.isEmpty,
            canAdd: false, canRemove: true,
            canDownload: tracks.contains { downloads.canDownload($0.trackGuid) },
            canRemoveDownload: tracks.contains { downloads.hasDownload($0.trackGuid) },
            canAddToPlaylist: !tracks.isEmpty, copyURL: item?.copyURL, perform: perform
        ))
    }
}

/// ADR 0044 item 15: the sheet of a row on a screen with `libraryRowActionMessages(player:)`. It is on the row, so its
/// arrow points at the row.
private struct RowMoreSheet: ViewModifier {
    @Environment(\.libraryRowActions) private var actions
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    let item: LibraryMoreItem?
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.moreSheet(for: item, isPresented: $isPresented) { action in
            playlists.message = nil
            if let item { actions?.perform(action, item: item, library: library, downloads: downloads) }
        }
    }
}

extension View {
    func rowMoreSheet(for item: LibraryMoreItem?, isPresented: Binding<Bool>) -> some View {
        modifier(RowMoreSheet(item: item, isPresented: isPresented))
    }

    func moreSheet(for item: LibraryMoreItem?, isPresented: Binding<Bool>,
                   perform: @escaping (MoreAction) -> Void) -> some View {
        modifier(LibraryItemMoreSheet(item: item, isPresented: isPresented, perform: perform))
    }
}

struct MoreButton: View {
    static let width: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("More", systemImage: "ellipsis").labelStyle(.iconOnly).frame(width: Self.width, height: 44)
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
