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
        let remaining = queue.context.dropFirst(queue.contextPosition.map { Int($0) + 1 } ?? 0)
        let history = QueueHistorySection(items: queue.history)
        return List {
            Section {
                if let current = queue.current {
                    QueueItemRow(item: current).earlyCoverRow(current.id, section: "current")
                }
            }
            UpNextSection(player: player)
            Section {
                ForEach(remaining) { item in
                    QueueItemRow(item: item).earlyCoverRow(item.id, section: "context")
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
            history
        }
        .earlyCoverList(
            EarlyCoverRow.rows([queue.current].compactMap { $0 }, id: \.id, section: "current", cover: \.cover)
            + EarlyCoverRow.rows(queue.upNext, id: \.id, section: "upNext", cover: \.cover)
            + EarlyCoverRow.rows(remaining, id: \.id, section: "context", cover: \.cover)
            + history.earlyRows
        )
        .durationColumn(for: durations)
        .libraryRowActions(player: player)
    }
}

private struct QueueHistorySection: View {
    let items: [QueueItem]

    private struct Entry: Identifiable {
        struct ID: Hashable {
            let itemID: String
            let occurrence: Int
        }
        let id: ID
        let item: QueueItem
    }

    private var entries: [Entry] {
        var counts: [String: Int] = [:]
        return items.reversed().map { item in
            let occurrence = counts[item.id, default: 0]
            counts[item.id] = occurrence + 1
            return Entry(id: Entry.ID(itemID: item.id, occurrence: occurrence), item: item)
        }.reversed()
    }

    var earlyRows: [EarlyCoverRow] {
        EarlyCoverRow.rows(entries, id: \.id, section: "history") { $0.item.cover }
    }

    var body: some View {
        Section {
            ForEach(entries) { entry in
                QueueItemRow(item: entry.item).earlyCoverRow(entry.id, section: "history")
            }
        } header: {
            Text("History").textCase(nil)
        }
    }
}

private struct QueueItemRow: View {
    let item: QueueItem
    /// An item can be in the context and in the history with one ID. Each occurrence has its own row.
    @State private var anchorID = UUID().uuidString

    // ADR 0044 item 51: the queue shows the shared track row.
    var body: some View {
        TrackRowLabel(trackGuid: item.trackGuid, title: item.title, isExplicit: item.isExplicit, subtitle: item.creditLine?.text ?? "",
                      cover: item.cover, duration: item.durationSeconds.map { Int($0) },
                      subtitleIsMuted: item.creditLine?.fallback ?? false, addTarget: item.libraryAdd,
                      anchorID: anchorID)
            .libraryRowFailure(anchorID: anchorID)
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
                    UpNextTrackRow(item: item) {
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

private struct UpNextTrackRow: View {
    @EnvironmentObject private var library: LibraryModel
    @EnvironmentObject private var downloads: DownloadModel
    @EnvironmentObject private var follows: FollowsModel
    @EnvironmentObject private var playlists: PersonalPlaylistsModel
    @EnvironmentObject private var undoCenter: UndoCenter
    @Environment(\.libraryRowActions) private var libraryActions
    @State private var showingMore = false
    let item: QueueItem
    let remove: () -> Void
    let adjust: (AccessibilityAdjustmentDirection) -> Void

    var body: some View {
        let state = downloads.state(trackGuid: item.trackGuid, library: library)
        let subject = item.informationSubject
        let actions = MusicIndexFFI.trackRowActions(input: TrackRowInput(
            place: .upNext, state: state, selecting: false, playable: true,
            privateFeed: item.reportSubject == nil, hasGuids: subject != nil
        ), language: appLanguage)
        ReorderRow {
            TrackRowLabel(trackGuid: item.trackGuid, title: item.title, isExplicit: item.isExplicit, subtitle: item.creditLine?.text ?? "",
                          cover: item.cover, duration: item.durationSeconds.map(Int.init),
                          subtitleIsMuted: item.creditLine?.fallback ?? false,
                          addTarget: item.libraryAdd, anchorID: item.id, more: { showingMore = true })
                .accessibilityElement(children: .combine)
                .accessibilityAdjustableAction(adjust)
            if !actions.menu.isEmpty { MoreButton { showingMore = true } }
        }
        .libraryRowFailure(anchorID: item.id)
        .trackRowActions(actions, title: item.title, isPresented: $showingMore,
                         reportSubject: item.reportSubject, informationSubject: subject, perform: perform)
    }

    private func perform(_ action: TrackRowAction) {
        if action == .removeFromUpNext {
            remove()
            return
        }
        guard let mapped = MoreAction(action) else { return }
        if let track = keptTrack(item.trackGuid, library: library, playlists: playlists) {
            libraryActions?.perform(mapped, item: LibraryMoreItem(track: track, anchorID: item.id),
                                    library: library, downloads: downloads, undoCenter: undoCenter)
        } else if action == .download {
            libraryActions?.add(item.libraryAdd, anchorID: item.id, client: follows.client,
                                library: library, downloads: downloads, undoCenter: undoCenter, download: true)
        }
    }
}

#endif
