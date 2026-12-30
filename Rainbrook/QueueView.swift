#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The queue screen as a sheet of the full player (ADR 0058 item 39). Its Select mode ends when the sheet closes
/// (musicindex ADR 0171 R-QUEUESELECT-1 item 7).
@MainActor
struct QueueView: View {
    @ObservedObject var player: RadioPlayer
    /// The title of the album of the current track, when the app knows it.
    let albumTitle: String?
    @Environment(\.dismiss) private var dismiss
    @State private var selection = ListSelection()

    var body: some View {
        NavigationStack {
            QueueList(player: player, selection: $selection)
                .undoPill(priority: 2)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    QueueToolBar(player: player, albumTitle: albumTitle, isVisible: !selection.isActive)
                }
                .libraryRowActions(player: player)
                .navigationTitle("Queue")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(selection.isActive ? "Cancel" : "Select") {
                            if selection.isActive { selection.end() } else { selection.start() }
                        }
                        .disabled(!selection.isActive && !player.queueRows.contains { $0.section != .history })
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                            .frame(minWidth: 44, minHeight: 44)
                    }
                }
        }
    }
}

/// The tools that fill the queue, and **History** (ADR 0034 §The tool bar of the queue screen). The bar keeps its
/// position, and it hides in Select mode.
private struct QueueToolBar: View {
    /// The place of a failure of **More from…**.
    static let anchorID = "queueToolBar"

    private struct Inputs: Equatable {
        let queue: MusicIndexFFI.QueueView
        let albumTitle: String?
        let feedGuids: [String]
        let releases: [LibraryRelease]
    }

    @ObservedObject var player: RadioPlayer
    let albumTitle: String?
    let isVisible: Bool
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    @ScaledMetric(relativeTo: .title3) private var iconSide = 24.0
    /// The reason why **Random Album** is not available.
    @State private var albumReason: QueueToolReason?
    @State private var more = QueueMore.notAvailable(reason: .noCurrentItem)
    @State private var showingHistory = false

    var body: some View {
        Group {
            if isVisible {
                VStack(spacing: 0) {
                    LibraryRowFailureLine(anchorID: Self.anchorID)
                    HStack(alignment: .top, spacing: 4) {
                        Button(action: addAlbum) { tool(Text("Random Album"), icon: Image(systemName: "dice")) }
                            .modifier(QueueToolState(isAvailable: albumReason == nil))
                            .accessibilityLabel("Add a Random Album")
                            .accessibilityIdentifier("addRandomAlbumButton")
                        moreTool.accessibilityIdentifier("queueMoreFromButton")
                        Button(action: openHistory) { tool(Text("History"), icon: Image(systemName: "clock.arrow.circlepath")) }
                            .modifier(QueueToolState(isAvailable: hasHistory))
                            .accessibilityIdentifier("queueHistoryButton")
                    }
                }
                .padding(.horizontal, 8)
                .background(.bar)
            }
        }
        .sheet(isPresented: $showingHistory) { QueueHistorySheet(player: player) }
        .onChange(of: Inputs(queue: player.queueView, albumTitle: albumTitle, feedGuids: player.queueFeedGuids,
                             releases: library.contents.releases), initial: true) { _, inputs in
            if case .notAvailable(let reason) = library.randomAlbum(queueFeedGuids: inputs.feedGuids, seed: 0) {
                albumReason = reason
            } else {
                albumReason = nil
            }
            more = player.queueMore(in: library, albumTitle: inputs.albumTitle)
        }
    }

    private var hasHistory: Bool {
        if case .available = player.queueHistory { true } else { false }
    }

    /// The menu with its items, or a gray button that shows the reason.
    @ViewBuilder
    private var moreTool: some View {
        let label = tool(Text("More from…"), icon: Image(uiImage: AlbumIcon.image(side: iconSide)))
        switch more {
        case .album(let album, let artistRelease):
            moreMenu(label) {
                albumItem(album)
                if let artistRelease { artistItem(artistRelease) }
            }
        case .artist(let release):
            moreMenu(label) { artistItem(release) }
        case .notAvailable(let reason):
            Button { undoCenter.notice(reason.text) } label: { label }
                .modifier(QueueToolState(isAvailable: false))
        }
    }

    private func moreMenu(_ label: some View, @ViewBuilder items: () -> some View) -> some View {
        // The menu opens above the button, and iOS then puts the first item at the bottom.
        // A glyph has the text color of the menu (musicindex ADR 0154 R-SLIDEICON-2 item 2).
        Menu { items().tint(.primary) } label: { label }.menuOrder(.fixed)
    }

    private func tool(_ title: Text, icon: Image) -> some View {
        VStack(spacing: 3) {
            icon.font(.title3).frame(height: iconSide)
            title.font(.caption2).multilineTextAlignment(.center)
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: 52)
        .contentShape(Rectangle())
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
    }

    private func albumItem(_ album: QueueMoreAlbum) -> some View {
        Button { addRest(of: album) } label: {
            menuItem(album.title.map { appText("More from “%@”", $0) } ?? appText("More from This Album"),
                     icon: Image(uiImage: AlbumIcon.image(side: 22)))
        }
    }

    private func artistItem(_ release: LibraryRelease) -> some View {
        Button { add(release.tracks, of: release) } label: {
            menuItem(appText("More from %@", release.artist), icon: Image(systemName: "music.microphone"))
        }
    }

    /// iOS shows the second text of a menu item as a smaller line.
    @ViewBuilder
    private func menuItem(_ text: String, icon: Image) -> some View {
        let lines = menuLines(text)
        Text(lines.title)
        if let detail = lines.detail { Text(detail) }
        icon
    }

    private func addAlbum() {
        let seed = UInt64.random(in: .min ... .max)
        switch library.randomAlbum(queueFeedGuids: player.queueFeedGuids, seed: seed) {
        case .available(let album): add(album.tracks, of: album)
        case .notAvailable(let reason): undoCenter.notice(reason.text)
        }
    }

    private func openHistory() {
        switch player.queueHistory {
        case .available: showingHistory = true
        case .notAvailable(let reason): undoCenter.notice(reason.text)
        }
    }

    private func addRest(of album: QueueMoreAlbum) {
        if let release = album.release {
            add((try? player.queueTracksToAdd(of: release)) ?? [], of: release)
        } else {
            libraryActions?.read(.releaseFeed(feedGuid: album.feedGuid, group: .music), anchorID: Self.anchorID,
                                 client: follows.client, library: library) { items in
                guard case .release(let release) = items else { return nil }
                let rest: [LibraryTrack]
                do { rest = try player.queueTracksToAdd(of: release) } catch { return error.localizedDescription }
                guard !rest.isEmpty else {
                    return queueMoreEmptyText(tracks: release.tracks, current: player.queueView.current)
                }
                add(rest, of: release)
                return nil
            }
        }
    }

    private func add(_ tracks: [LibraryTrack], of album: LibraryRelease) {
        let items = tracks.map(\.queueItem)
        if case .notPlayable(let reason) = player.addToQueue(items) { undoCenter.notice(reason); return }
        let added = items.filter { playBlock(isExplicit: $0.isExplicit) == nil }
        undoCenter.addedAlbumToQueue(album, ids: added.map(\.id))
    }
}

/// A tool that is not available is gray and accepts a tap, which shows the reason (musicindex ADR 0171 R-QUEUELOOK-3
/// item 4).
private struct QueueToolState: ViewModifier {
    let isAvailable: Bool

    func body(content: Content) -> some View {
        content
            .tint(isAvailable ? nil : Color.textMuted)
            .accessibilityValue(isAvailable ? Text(verbatim: "") : Text("Not available"))
    }
}

/// The history of the queue. A row plays on a tap, and its menu is that of a row of **Next from**.
private struct QueueHistorySheet: View {
    @ObservedObject var player: RadioPlayer
    @Environment(\.dismiss) private var dismiss

    private var rows: [QueueRow] {
        if case .available(let rows) = player.queueHistory { rows } else { [] }
    }

    var body: some View {
        let rows = rows
        NavigationStack {
            List {
                ForEach(rows, id: \.id) { row in
                    QueueTrackRow(player: player, row: row, selection: .constant(ListSelection())) {}
                        .earlyCoverRow(row.id, section: "rows")
                }
            }
            .accessibilityIdentifier("queueHistoryList")
            .listStyle(.plain)
            .earlyCoverList(EarlyCoverRow.rows(rows, id: \.id, section: "rows") { $0.item.cover })
            .undoPill(priority: 3)
            .libraryRowActions(player: player)
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
        }
    }
}

private extension DynamicTypeSize {
    /// The texts of a row of controls do not fit on one line in French from this size. `AnyLayout` keeps the same views
    /// at each size. The accessibility audit does not follow a text into the other copy of a `ViewThatFits`.
    var stacksQueueControls: Bool { self >= .xxxLarge }
}

/// The list of the queue (ADR 0034) with its Select mode (musicindex ADR 0171).
@MainActor
private struct QueueList: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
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
        return List {
            Section {
                if let current {
                    CurrentQueueRow(item: current, playBlock: player.queueView.currentBlock).earlyCoverRow(current.id, section: "current")
                }
            }
            Section {
                if upNext.isEmpty {
                    Text("Play Next and Add to Queue put a track here.")
                        .foregroundStyle(.textMuted)
                        .frame(minHeight: 44)
                } else {
                    trackRows(upNext).onMove(perform: player.moveUpNext)
                }
            } header: {
                queueHeader(upNext).textCase(nil)
            }
            if !context.isEmpty {
                Section {
                    trackRows(context)
                } header: {
                    Text(QueueContextTitle.header(player.queueView.contextTitle)).foregroundStyle(.textMuted).textCase(nil)
                }
            }
        }
        .accessibilityIdentifier("queueList")
        .listStyle(.plain)
        .earlyCoverList(
            EarlyCoverRow.rows([current].compactMap { $0 }, id: \.id, section: "current", cover: \.cover)
            + EarlyCoverRow.rows(upNext + context, id: \.id, section: "rows") { $0.item.cover }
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
    }

    @ViewBuilder
    private func queueHeader(_ rows: [QueueRow]) -> some View {
        if rows.isEmpty || selection.isActive {
            Text("Queue").foregroundStyle(.textMuted)
        } else {
            let layout = dynamicTypeSize.stacksQueueControls
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout())
            layout {
                Text("Queue").foregroundStyle(.textMuted)
                queueHeaderActions(rows).frame(maxWidth: .infinity, alignment: .trailing)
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
    let playBlock: PlayBlock?

    var body: some View {
        QueueItemLabel(item: item)
            .grayRow(playBlock != nil)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("queueCurrentRow")
    }
}

/// musicindex ADR 0171 R-QUEUELOOK-1: the cover, the title and the artist, with no state icon and no duration.
private struct QueueItemLabel: View {
    let item: QueueItem

    var body: some View {
        TrackRowLabel(trackGuid: item.trackGuid, title: item.title, isExplicit: item.isExplicit, subtitle: item.creditLine?.text ?? "",
                      cover: item.cover, duration: nil,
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let player: RadioPlayer
    let rows: [QueueSelectedRow]
    let selection: QueueSelection
    let end: () -> Void

    var body: some View {
        // At a large text size, the count is above the two buttons.
        let layout = dynamicTypeSize.stacksQueueControls ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(ZStackLayout())
        layout {
            count
            HStack {
                removeButton
                Spacer(minLength: 0)
                menu
            }
            .minimumScaleFactor(0.5)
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
        // The destructive role replaces the tint with the system red, which has 3.36:1 on the light bar.
        Button { run(selection.remove.action) } label: {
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
        case .notPlayable(let reason):
            undoCenter.notice(reason)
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
            playBlock: row.playBlock, place: place, state: state, selecting: selection.isActive, playable: true,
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
        .grayRow(row.playBlock != nil)
        .moveDisabled(selection.isActive)
        .trackRowActions(actions, title: item.title, isPresented: $showingMore,
                         reportSubject: item.reportSubject, informationSubject: subject, isPrivate: item.isPrivate, perform: perform)
    }

    /// A part of the empty space at the right of the last icon. The target goes into the margin of the row there, so the
    /// title keeps its width (musicindex ADR 0171 R-QUEUELOOK-1 item 4).
    private static let iconMargin: CGFloat = 10

    private var playButton: some View {
        Button {
            guard let index else { return }
            if case .notPlayable(let reason) = player.playRow(section: row.section, index: index) { undoCenter.notice(reason) }
        } label: {
            QueueItemLabel(item: item)
        }
        .buttonStyle(.plain)
        .blockedValue(row.playBlock)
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
