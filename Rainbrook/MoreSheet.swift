#if os(iOS)
import SwiftUI
import UIKit
import MusicIndexFFI
import RainbrookCore

@MainActor
struct MoreSheet: ViewModifier {
    @EnvironmentObject private var undoCenter: UndoCenter
    var report = ContentReport()
    let title: String
    @Binding var isPresented: Bool
    let canPlay: Bool
    var canDownload = false
    var canRemoveDownload = false
    var canAddToPlaylist = false
    var copyURL: String?
    /// Nil for an item that the index does not hold (musicindex ADR 0164 R-EXPLICIT-6 item 3).
    var reportSubject: ReportSubject?
    let perform: (MoreAction) -> Void

    private func performAction(_ action: MoreAction) {
        // These actions show a pill, or end the pill themselves.
        if ![MoreAction.playNext, .addToQueue, .addToLibrary, .download, .removeFromLibrary, .removeDownload,
             .deletePlaylist, .removeFromPlaylist].contains(action) { undoCenter.action() }
        perform(action)
    }

    func body(content: Content) -> some View {
        content.confirmationDialog(title, isPresented: $isPresented, titleVisibility: .visible) {
            Button("Play Next") { performAction(.playNext) }.disabled(!canPlay)
            Button("Add to Queue") { performAction(.addToQueue) }.disabled(!canPlay)
            if canDownload {
                Button("Download") { performAction(.download) }
            }
            if canRemoveDownload {
                Button("Remove Download") { performAction(.removeDownload) }
            }
            if canAddToPlaylist { Button("Add to Playlist…") { performAction(.addToPlaylist) } }
            if let copyURL {
                Button(PrivateFeedText.copyURL) { undoCenter.action(); UIPasteboard.general.string = copyURL }
            }
            Button("Remove from Library", role: .destructive) { performAction(.removeFromLibrary) }
            if let reportSubject {
                Button { report.open(reportSubject) } label: { ReportMenuLabel() }
            }
            Button("Cancel", role: .cancel) { undoCenter.action() }
        }
        .contentReportSheet(report)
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
            canDownload: tracks.contains { downloads.canDownload($0) },
            canRemoveDownload: tracks.contains { downloads.hasDownload($0.trackGuid) },
            canAddToPlaylist: !tracks.isEmpty, copyURL: item?.copyURL,
            reportSubject: item?.reportSubject, perform: perform
        ))
    }
}

/// ADR 0044 item 15: the sheet of a row on a screen with `libraryRowActions(player:)`. It is on the row, so its
/// arrow points at the row.
private struct RowMoreSheet: ViewModifier {
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var actions
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    let item: LibraryMoreItem?
    @Binding var isPresented: Bool

    func body(content: Content) -> some View {
        content.moreSheet(for: item, isPresented: $isPresented) { action in
            if let item { actions?.perform(action, item: item, library: library, downloads: downloads, undoCenter: undoCenter) }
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
        // The text color, on each page. The ⋯ of the page bar keeps the accent.
        .foregroundStyle(Color.primary)
        // A larger icon goes out of its target.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

/// `selected` is the number of tracks that the person selected. Nil means that `items` has each selected track. The queue
/// takes no item that the explicit setting blocks (musicindex ADR 0164 R-EXPLICIT-3 item 10), so the pill does not count it.
@MainActor
func addToUpNext(_ action: MoreAction, items: [QueueItem], selected: Int? = nil, player: RadioPlayer,
                 undoCenter: UndoCenter, startIfIdle: Bool = false) {
    guard !items.isEmpty else { return }
    let inserted = items.map { $0.withNewID() }
    let place: UpNextPlace
    let result: QueueResult
    switch action {
    case .playNext: (place, result) = (.next, player.playNext(inserted, startIfIdle: startIfIdle))
    case .addToQueue: (place, result) = (.end, player.addToQueue(inserted, startIfIdle: startIfIdle))
    default: return
    }
    switch result {
    case .play: return
    case .notPlayable(let reason): undoCenter.notice(reason)
    default:
        let added = inserted.filter { playBlock(isExplicit: $0.isExplicit) == nil }
        undoCenter.addedToUpNext(place: place, ids: added.map(\.id), selected: selected ?? added.count)
    }
}

@MainActor
func playPageItems(_ items: [QueueItem], title: String, page: QueuePage?, player: RadioPlayer, undoCenter: UndoCenter) {
    switch player.playContext(items, at: 0, title: title, page: page, clearUpNext: true) {
    case .removed(let removed): undoCenter.removedFromQueue(removed)
    case .notPlayable(let reason): undoCenter.notice(reason)
    default: break
    }
}

@MainActor
func performPagePlay(_ action: PlayButtonAction, items: [QueueItem], selected: Int? = nil, title: String,
                     page: QueuePage?, player: RadioPlayer, undoCenter: UndoCenter) {
    switch action {
    case .play:
        playPageItems(items, title: title, page: page, player: player, undoCenter: undoCenter)
    case .playNext:
        addToUpNext(.playNext, items: items, selected: selected, player: player, undoCenter: undoCenter,
                    startIfIdle: true)
    case .addToQueue:
        addToUpNext(.addToQueue, items: items, selected: selected, player: player, undoCenter: undoCenter,
                    startIfIdle: true)
    }
}
#endif
