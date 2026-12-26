#if os(iOS)
import SwiftUI
import MusicIndexFFI
import RainbrookCore

/// The queue screen as a sheet of the full player (ADR 0058 item 39).
@MainActor
struct QueueView: View {
    @ObservedObject var player: RadioPlayer
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            QueueList(player: player)
                .undoPill(priority: 2)
                .navigationTitle("Up Next")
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

/// The list of the queue (ADR 0034). The Up Next sheet of the player shows it.
@MainActor
struct QueueList: View {
    @ObservedObject var player: RadioPlayer

    private var durations: [Int?] {
        let queue = player.queueView
        return ([queue.current].compactMap { $0 } + queue.upNext + queue.context + queue.history)
            .map { $0.durationSeconds.map { Int($0) } }
    }

    var body: some View {
        let queue = player.queueView
        let remaining = QueueRowEntry.entries(queue.context).dropFirst(queue.contextPosition.map { Int($0) + 1 } ?? 0)
        let history = QueueRowEntry.entries(queue.history)
        return List {
            Section {
                if let current = queue.current {
                    CurrentQueueRow(item: current).earlyCoverRow(current.id, section: "current")
                }
            }
            UpNextSection(player: player)
            Section {
                ForEach(remaining) { entry in
                    QueueEntryRow(player: player, entry: entry, place: .context, section: .context)
                        .earlyCoverRow(entry.id, section: "context")
                }
            } header: {
                VStack(alignment: .leading) {
                    Text("Playing from")
                    if let title = QueueContextTitle.shown(player.queueView.contextTitle) {
                        Text(title)
                    }
                }
                .textCase(nil)
            }
            Section {
                ForEach(history) { entry in
                    QueueEntryRow(player: player, entry: entry, place: .history, section: .history)
                        .earlyCoverRow(entry.id, section: "history")
                }
            } header: {
                Text("History").textCase(nil)
            }
        }
        .earlyCoverList(
            EarlyCoverRow.rows([queue.current].compactMap { $0 }, id: \.id, section: "current", cover: \.cover)
            + EarlyCoverRow.rows(queue.upNext, id: \.id, section: "upNext", cover: \.cover)
            + EarlyCoverRow.rows(remaining, id: \.id, section: "context") { $0.item.cover }
            + EarlyCoverRow.rows(history, id: \.id, section: "history") { $0.item.cover }
        )
        .durationColumn(for: durations)
        .libraryRowActions(player: player)
    }
}

/// The current row has no tap, slide or menu (musicindex ADR 0170 R-QUEUEROW-1 item 4 and R-QUEUEROW-3 item 3).
private struct CurrentQueueRow: View {
    let item: QueueItem
    @State private var anchorID = UUID().uuidString

    var body: some View {
        QueueItemLabel(item: item, anchorID: anchorID)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("queueCurrentRow")
            .libraryRowFailure(anchorID: anchorID)
    }
}

/// ADR 0044 item 51: the queue shows the shared track row.
private struct QueueItemLabel: View {
    let item: QueueItem
    let anchorID: String
    var more: (() -> Void)?

    var body: some View {
        TrackRowLabel(trackGuid: item.trackGuid, title: item.title, isExplicit: item.isExplicit, subtitle: item.creditLine?.text ?? "",
                      cover: item.cover, duration: item.durationSeconds.map { Int($0) },
                      subtitleIsMuted: item.creditLine?.fallback ?? false, addTarget: item.libraryAdd,
                      anchorID: anchorID, more: more)
    }
}

/// A row of **Playing from** or **History** (musicindex ADR 0170 R-QUEUEROW-1 and R-QUEUEROW-2).
private struct QueueEntryRow: View {
    let player: RadioPlayer
    let entry: QueueRowEntry
    let place: TrackRowPlace
    let section: QueueSection

    var body: some View {
        // An item can be in the context and in the history with one ID, so the place is a part of the anchor.
        QueueTrackRow(player: player, item: entry.item, place: place,
                      anchorID: "\(place) \(entry.id.itemID) \(entry.id.occurrence)") {
            player.playRow(section: section, index: entry.index)
        }
    }
}

@MainActor
private struct UpNextSection: View {
    @EnvironmentObject private var undoCenter: UndoCenter
    @ObservedObject var player: RadioPlayer

    private func remove(_ offsets: IndexSet) {
        let items = offsets.filter(player.queueView.upNext.indices.contains).map {
            IndexedQueueItem(index: $0, item: player.queueView.upNext[$0])
        }
        guard !items.isEmpty else { return }
        player.removeUpNext(at: offsets)
        undoCenter.removed(Removal(item: .track, title: items[0].item.title, count: UInt32(clamping: items.count)),
                           undo: .upNext(items))
    }

    var body: some View {
        Section {
            if player.queueView.upNext.isEmpty {
                Text("Play Next and Add to Queue put a track here.")
                    .foregroundStyle(.secondary)
                    .frame(minHeight: 44)
            } else {
                ForEach(player.queueView.upNext) { item in
                    QueueTrackRow(player: player, item: item, place: .upNext, anchorID: item.id) {
                        if let index = player.queueView.upNext.firstIndex(where: { $0.id == item.id }) {
                            player.playRow(section: .upNext, index: index)
                        }
                    } remove: {
                        if let index = player.queueView.upNext.firstIndex(where: { $0.id == item.id }) {
                            remove(IndexSet(integer: index))
                        }
                    } adjust: { direction in
                        guard let index = player.queueView.upNext.firstIndex(where: { $0.id == item.id }) else { return }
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
                    .earlyCoverRow(item.id, section: "upNext")
                }
                .onMove(perform: player.moveUpNext)
            }
        } header: {
            HStack {
                Text("Up Next")
                Spacer()
                if !player.queueView.upNext.isEmpty {
                    Button("Clear") { remove(IndexSet(player.queueView.upNext.indices)) }
                        .frame(minWidth: 44, minHeight: 44)
                }
            }
            .textCase(nil)
        }
    }
}

/// A row of the queue that plays on a tap. A row of **Up Next** also has the drag handle and Remove.
private struct QueueTrackRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    @State private var showingMore = false
    let player: RadioPlayer
    let item: QueueItem
    let place: TrackRowPlace
    let anchorID: String
    let play: () -> Void
    var remove: () -> Void = {}
    var adjust: ((AccessibilityAdjustmentDirection) -> Void)?

    var body: some View {
        let state = downloads.state(trackGuid: item.trackGuid, library: library)
        let subject = item.informationSubject
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            place: place, state: state, selecting: false, playable: true,
            privateFeed: item.reportSubject == nil, hasGuids: subject != nil
        ), language: appLanguage)
        Group {
            if let adjust {
                ReorderRow {
                    playButton.accessibilityAdjustableAction(adjust)
                    if !actions.menu.isEmpty { MoreButton { showingMore = true } }
                }
            } else {
                HStack {
                    playButton
                    if !actions.menu.isEmpty { MoreButton { showingMore = true } }
                }
            }
        }
        .libraryRowFailure(anchorID: anchorID)
        .trackRowActions(actions, title: item.title, isPresented: $showingMore,
                         reportSubject: item.reportSubject, informationSubject: subject, perform: perform)
    }

    private var playButton: some View {
        Button(action: play) {
            QueueItemLabel(item: item, anchorID: anchorID, more: { showingMore = true })
        }
        .buttonStyle(.plain)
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
            performTrackAction(action, trackGuid: item.trackGuid, addTarget: item.libraryAdd, anchorID: anchorID,
                               actions: libraryActions, client: follows.client, library: library,
                               playlists: playlists, downloads: downloads, undoCenter: undoCenter)
        }
    }
}

#endif
