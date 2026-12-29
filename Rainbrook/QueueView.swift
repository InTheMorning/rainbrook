#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The queue screen as a sheet of the full player (ADR 0058 item 39). Its Select mode ends when the sheet closes
/// (musicindex ADR 0171 R-QUEUESELECT-1 item 7).
@MainActor
struct QueueView: View {
    @ObservedObject var player: RadioPlayer
    @Environment(\.dismiss) private var dismiss
    @State private var selection = ListSelection()

    var body: some View {
        NavigationStack {
            QueueList(player: player, selection: $selection)
                .undoPill(priority: 2)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    RandomAlbumBar(player: player, isVisible: !selection.isActive)
                }
                .navigationTitle("Queue")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(selection.isActive ? "Cancel" : "Select") {
                            if selection.isActive { selection.end() } else { selection.start() }
                        }
                        .disabled(!selection.isActive && player.queueRows.isEmpty)
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
        }
    }
}

private struct RandomAlbumBar: View {
    private struct Inputs: Equatable {
        let feedGuids: [String]
        let releases: [LibraryRelease]
    }

    @ObservedObject var player: RadioPlayer
    let isVisible: Bool
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @State private var canAddAlbum = false

    var body: some View {
        Group {
            if isVisible {
                Button(action: addAlbum) {
                    Label("Add a Random Album", systemImage: "dice")
                        .labelStyle(.titleAndIcon)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .background(.bar)
                .disabled(!canAddAlbum)
                .accessibilityIdentifier("addRandomAlbumButton")
            }
        }
        .onChange(of: Inputs(feedGuids: player.queueFeedGuids, releases: library.contents.releases), initial: true) {
            canAddAlbum = library.randomAlbum(queueFeedGuids: player.queueFeedGuids, seed: 0) != nil
        }
    }

    private func addAlbum() {
        let seed = UInt64.random(in: .min ... .max)
        guard let album = library.randomAlbum(queueFeedGuids: player.queueFeedGuids, seed: seed) else { return }
        let items = album.tracks.map(\.queueItem)
        player.addToQueue(items)
        undoCenter.addedAlbumToQueue(album, ids: items.map(\.id))
    }
}

/// The list of the queue (ADR 0034) with its Select mode (musicindex ADR 0171).
@MainActor
private struct QueueList: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @ObservedObject var player: RadioPlayer
    @Binding var selection: ListSelection

    private var selectedRows: [QueueSelectedRow] {
        player.queueRows.filter { selection.selected.contains($0.id) }.map {
            QueueSelectedRow(id: $0.id, state: downloads.state(trackGuid: $0.item.trackGuid, library: library))
        }
    }

    var body: some View {
        let current = player.queueView.current
        let rows = player.queueRows
        let upNext = rows.filter { $0.section == .upNext }
        let context = rows.filter { $0.section == .context }
        let history = rows.filter { $0.section == .history }
        return List {
            Section {
                if let current {
                    CurrentQueueRow(item: current).earlyCoverRow(current.id, section: "current")
                }
            }
            Section {
                if upNext.isEmpty {
                    Text("Play Next and Add to Queue put a track here.")
                        .foregroundStyle(.secondary)
                        .frame(minHeight: 44)
                } else {
                    trackRows(upNext).onMove(perform: player.moveUpNext)
                }
            } header: {
                queueHeader(upNext).textCase(nil)
            }
            Section {
                trackRows(context)
            } header: {
                Text(QueueContextTitle.header(player.queueView.contextTitle)).textCase(nil)
            }
            Section {
                trackRows(history)
            } header: {
                Text("History").textCase(nil)
            }
        }
        .listStyle(.plain)
        .earlyCoverList(
            EarlyCoverRow.rows([current].compactMap { $0 }, id: \.id, section: "current", cover: \.cover)
            + EarlyCoverRow.rows(rows, id: \.id, section: "rows") { $0.item.cover }
        )
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if selection.isActive {
                let selected = selectedRows
                QueueSelectionBar(player: player, rows: selected, selection: player.queueSelection(selected)) { selection.end() }
            } else {
                LibraryRowFailureLine(anchorID: QueueSelectionBar.anchorID)
            }
        }
        // Each queue change gives new rows, also while the screen does not draw.
        .onReceive(player.$queueRows) { _ in
            if selection.isActive { selection.keep(player.queueSelection(selectedRows).rows) }
        }
        .libraryRowActions(player: player)
    }

    @ViewBuilder
    private func queueHeader(_ rows: [QueueRow]) -> some View {
        if rows.isEmpty || selection.isActive {
            Text("Queue")
        } else {
            ViewThatFits(in: .horizontal) {
                HStack {
                    Text("Queue")
                    Spacer()
                    queueHeaderActions(rows)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Queue")
                    queueHeaderActions(rows).frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
    }

    private func queueHeaderActions(_ rows: [QueueRow]) -> some View {
        HStack(spacing: 16) {
            Button { player.shuffleUpNext() } label: {
                Text("Shuffle").frame(minWidth: 44, minHeight: 44)
            }
            .disabled(!player.canShuffleUpNext)
            .accessibilityIdentifier("queueShuffleButton")
            Button { remove(rows) } label: {
                Text("Clear").frame(minWidth: 44, minHeight: 44)
            }
        }
        .buttonStyle(.borderless)
    }

    private func trackRows(_ rows: [QueueRow]) -> some DynamicViewContent {
        ForEach(rows, id: \.id) { row in
            QueueTrackRow(player: player, row: row, selection: $selection) { remove([row]) }
                .earlyCoverRow(row.id, section: "rows")
        }
    }

    /// Removes rows of **Queue**.
    private func remove(_ removed: [QueueRow]) {
        let ids = Set(removed.map(\.id))
        let items = player.queueRows.filter { $0.section == .upNext && ids.contains($0.id) }
            .map { IndexedQueueItem(index: Int($0.index), item: $0.item) }
        guard !items.isEmpty else { return }
        player.removeUpNext(at: IndexSet(items.map { Int($0.index) }))
        undoCenter.removedFromQueue(items)
    }
}

/// The current row has no tap, slide, menu or selection (musicindex ADR 0170 R-QUEUEROW-1 item 4 and R-QUEUEROW-3
/// item 3, ADR 0171 R-QUEUESELECT-1 item 2).
private struct CurrentQueueRow: View {
    let item: QueueItem

    var body: some View {
        QueueItemLabel(item: item)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("queueCurrentRow")
    }
}

/// musicindex ADR 0171 R-QUEUELOOK-1: the cover, the title and the artist, with no state icon and no duration.
private struct QueueItemLabel: View {
    let item: QueueItem

    var body: some View {
        TrackRowLabel(trackGuid: item.trackGuid, title: item.title, isExplicit: item.isExplicit, subtitle: item.creditLine?.text ?? "",
                      cover: item.cover, duration: nil, subtitleIsMuted: item.creditLine?.fallback ?? false,
                      isPrivate: item.isPrivate, showsState: false)
    }
}

/// musicindex ADR 0171 R-QUEUESELECT-2: the batch actions on the selected rows. An action ends Select mode.
private struct QueueSelectionBar: View {
    /// The place of a failure of a batch action.
    static let anchorID = "queueSelectionBar"

    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    let player: RadioPlayer
    let rows: [QueueSelectedRow]
    let selection: QueueSelection
    let end: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                removeButton
                Spacer()
                count
                Spacer()
                menu
            }
            // At a large text size, the count is above the two buttons.
            VStack(spacing: 0) {
                count
                HStack {
                    removeButton
                    Spacer(minLength: 0)
                    menu
                }
                .minimumScaleFactor(0.5)
            }
        }
        .lineLimit(1)
        .padding(.horizontal)
        .background(.bar)
    }

    private var count: some View {
        Text(selection.countText).font(.subheadline)
            .accessibilityIdentifier("queueSelectionCount")
    }

    private var removeButton: some View {
        Button(role: .destructive) { run(selection.remove.action) } label: {
            Text(selection.remove.label).frame(minWidth: 44, minHeight: 44)
        }
        .tint(Color(token: ColorTokens.danger))
        .disabled(!selection.remove.active)
        .accessibilityIdentifier("queueSelectionRemove")
    }

    private var menu: some View {
        Menu {
            ForEach(selection.actions, id: \.action) { item in
                Button(item.label) { run(item.action) }.disabled(!item.active)
            }
        } label: {
            Text("Actions").frame(minWidth: 44, minHeight: 44)
        }
        // The menu opens above the button, and iOS then puts the first item at the bottom.
        .menuOrder(.fixed)
        .disabled(!selection.actionsActive)
    }

    private func run(_ action: QueueBatchAction) {
        let result = player.batch(action, rows: rows)
        end()
        switch result {
        case .removed(let items):
            undoCenter.removedFromQueue(items)
        case .copied(let place, _, let ids):
            undoCenter.addedToUpNext(place: place, ids: ids, selected: ids.count)
        case .runBatch(let action, let items):
            guard let action = MoreAction(action) else { return }
            libraryActions?.batch(action, items: items, selected: rows.count, anchorID: Self.anchorID, client: follows.client, library: library,
                                  playlists: playlists, downloads: downloads, undoCenter: undoCenter)
        case .none, .play, .restart, .playStation, .cue, .endOfQueue:
            break
        }
    }
}

private extension MoreAction {
    /// The batch actions that the app does. The crate does the other ones.
    init?(_ action: QueueBatchAction) {
        switch action {
        case .addToPlaylist: self = .addToPlaylist
        case .addToLibrary: self = .addToLibrary
        case .download: self = .download
        case .remove, .playNext, .addToQueue: return nil
        }
    }
}

/// A row that plays on a tap (musicindex ADR 0170). In Select mode, a tap selects it (musicindex ADR 0171
/// R-QUEUESELECT-1). A row of **Queue** also has the drag handle and Remove.
private struct QueueTrackRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    @State private var showingMore = false
    let player: RadioPlayer
    let row: QueueRow
    @Binding var selection: ListSelection
    let remove: () -> Void

    private var item: QueueItem { row.item }
    /// The index now. The queue can change while a menu is open.
    private var index: Int? { player.queueRows.first { $0.id == row.id }.map { Int($0.index) } }

    private var place: TrackRowPlace {
        switch row.section {
        case .upNext: .upNext
        case .context: .context
        case .history: .history
        }
    }

    var body: some View {
        let state = downloads.state(trackGuid: item.trackGuid, library: library)
        let subject = item.informationSubject
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            place: place, state: state, selecting: selection.isActive, playable: true,
            privateFeed: item.reportSubject == nil, hasGuids: subject != nil
        ), language: appLanguage)
        // One container, so the List knows that the row is one view. With a condition at the top, the List makes each row of
        // the queue to count its views, also the rows that do not show.
        HStack(spacing: 0) {
            if selection.isActive {
                selectButton
            } else if row.section == .upNext {
                ReorderRow(handleEdge: .trailing) {
                    playButton.accessibilityAdjustableAction(adjust)
                    MoreButton { showingMore = true }
                }
                .padding(.trailing, -Self.iconMargin)
                .libraryRowFailure(anchorID: row.id)
            } else {
                HStack(spacing: 0) {
                    playButton
                    MoreButton { showingMore = true }
                }
                .padding(.trailing, -Self.iconMargin)
                .libraryRowFailure(anchorID: row.id)
            }
        }
        .moveDisabled(selection.isActive)
        .trackRowActions(actions, title: item.title, isPresented: $showingMore,
                         reportSubject: item.reportSubject, informationSubject: subject, perform: perform)
    }

    /// A part of the empty space at the right of the last icon. The target goes into the margin of the row there, so the
    /// title keeps its width (musicindex ADR 0171 R-QUEUELOOK-1 item 4).
    private static let iconMargin: CGFloat = 10

    private var playButton: some View {
        Button {
            if let index { player.playRow(section: row.section, index: index) }
        } label: {
            QueueItemLabel(item: item)
        }
        .buttonStyle(.plain)
    }

    private var selectButton: some View {
        let selected = selection.selected.contains(row.id)
        return Button {
            selection.toggle(row.id, selectable: Set(player.queueRows.map(\.id)))
        } label: {
            HStack {
                SelectionCircle(selected: selected)
                QueueItemLabel(item: item)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection) {
        guard let index else { return }
        switch direction {
        case .increment:
            if index + 1 < player.queueView.upNext.count {
                player.moveUpNext(from: IndexSet(integer: index), to: index + 2)
            }
        case .decrement:
            if index > 0 { player.moveUpNext(from: IndexSet(integer: index), to: index - 1) }
        @unknown default: break
        }
    }

    private func perform(_ action: TrackRowAction) {
        switch action {
        case .removeFromUpNext:
            remove()
        case .playNext:
            addToUpNext(.playNext, items: [item], player: player, undoCenter: undoCenter)
        case .addToQueue:
            addToUpNext(.addToQueue, items: [item], player: player, undoCenter: undoCenter)
        default:
            guard let libraryActions else { return }
            performTrackAction(action, trackGuid: item.trackGuid, addTarget: item.libraryAdd, anchorID: row.id,
                               actions: libraryActions, client: follows.client, library: library,
                               playlists: playlists, downloads: downloads, undoCenter: undoCenter)
        }
    }
}

#endif
