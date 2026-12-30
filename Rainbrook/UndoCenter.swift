#if os(iOS)
import SwiftUI
import UIKit
import MusicIndexFFI
import RainbrookCore

@MainActor
final class UndoCenter: ObservableObject {
    @Published private(set) var view = PillView(pill: nil, undo: nil)
    let undoManager = UndoManager()
    @Published var reopenPlaylist: String?
    @Published private var hosts: [UUID: (priority: Int, order: UInt64)] = [:]
    private var hostOrder: UInt64 = 0
    private var pills = UndoPills()
    private var timer: Task<Void, Never>?
    private var library: LibraryModel?
    private var playlists: PersonalPlaylistsModel?
    private var player: RadioPlayer?
    private var stationRestored: (() -> Void)?

    func configure(library: LibraryModel, playlists: PersonalPlaylistsModel, player: RadioPlayer,
                   stationRestored: @escaping () -> Void) {
        self.library = library
        self.playlists = playlists
        self.player = player
        self.stationRestored = stationRestored
        library.willReplaceModel = { [weak self] in self?.libraryReplaced() }
    }

    private func libraryReplaced() {
        apply(pills.libraryReplaced(nowMs: Self.nowMs))
    }

    private static var nowMs: UInt64 { UInt64(ProcessInfo.processInfo.systemUptime * 1_000) }

    private var undoTime: UndoPillTime { UIAccessibility.isVoiceOverRunning ? .untilNextAction : .usual }

    func removed(_ removal: Removal, undo: ActionMessage.Undo) {
        apply(pills.removed(removal, undo: undo,
                            time: undoTime, nowMs: Self.nowMs))
    }

    func removedFromQueue(_ items: [IndexedQueueItem]) {
        guard let first = items.first else { return }
        removed(Removal(item: .track, title: first.item.title, count: UInt32(clamping: items.count)), undo: .upNext(items))
    }

    func nextNumber() -> UInt64 { pills.nextNumber() }

    func added(_ addition: Addition, number: UInt64, undo: ActionMessage.Undo) {
        apply(pills.added(addition, number: number, undo: undo, time: undoTime, nowMs: Self.nowMs))
    }

    func addedToUpNext(place: UpNextPlace, ids: [String], selected: Int) {
        added(Addition(to: .upNext(place: place), selected: UInt32(clamping: selected),
                       added: UInt32(clamping: ids.count)), number: nextNumber(),
              undo: .addedToUpNext(ids: ids))
    }

    func addedAlbumToQueue(_ album: LibraryRelease, ids: [String]) {
        let count = UInt32(clamping: ids.count)
        let number = nextNumber()
        apply(pills.added(Addition(to: .upNextAlbum(title: album.title), selected: count, added: count),
                          number: number, undo: .addedToUpNext(ids: ids),
                          artwork: album.cover.map(EntityCoverArtwork.image) ?? .placeholder,
                          time: undoTime, nowMs: Self.nowMs))
    }

    /// Shows the reason why a control is not available (musicindex ADR 0174 R-NOTICE-8).
    func notice(_ text: String, spoken: String? = nil) {
        apply(pills.notice(text, spoken: spoken, time: undoTime, nowMs: Self.nowMs))
    }

    var spoken: String? { pills.spoken }

    func artwork(for pill: Pill) -> EntityCoverArtwork? {
        pill.undo.flatMap { pills.artwork(number: $0) }
    }

    /// `selected` is the number of tracks that the person selected.
    func added(_ entries: AddedPlaylistEntries, selected: Int) {
        added(Addition(to: .playlist(title: entries.name), selected: UInt32(clamping: selected),
                       added: UInt32(clamping: entries.entryIDs.count)), number: nextNumber(),
              undo: .playlistEntries(entries))
    }

    func action() {
        reopenPlaylist = nil
        apply(pills.action())
    }
    func undo(number: UInt64) {
        let removal = pills.removal(number: number)
        apply(pills.undo(number: number, nowMs: Self.nowMs), removal: removal)
    }
    func background() { apply(pills.background()) }

    func appeared(_ id: UUID, priority: Int) {
        hostOrder += 1
        hosts[id] = (priority, hostOrder)
    }
    func disappeared(_ id: UUID) { hosts.removeValue(forKey: id) }
    func isFront(_ id: UUID) -> Bool {
        hosts.max { lhs, rhs in
            lhs.value.priority == rhs.value.priority
                ? lhs.value.order < rhs.value.order : lhs.value.priority < rhs.value.priority
        }?.key == id
    }

    /// Takes back only what the action added, and keeps an item that the person changed after it (musicindex ADR 0174
    /// R-NOTICE-6 items 7 to 9). When the Library cannot be saved, the items stay with their downloads.
    private func undoAddition(_ number: UInt64) {
        guard let library else { return }
        let downloads = DownloadModel.shared
        let later = downloads.laterDownloads(number: number)
        let kept = library.batchKept(number: number, laterDownloads: later)
        guard library.send(.undoAddBatch(undo: number, laterDownloads: later)) else { return }
        downloads.undoBatch(number: number, keep: kept)
    }

    private func apply(_ effects: [UndoEffect], removal: Removal? = nil) {
        let previousUndo = view.undo
        view = pills.view
        if previousUndo != view.undo {
            undoManager.removeAllActions()
            if let number = view.undo {
                undoManager.registerUndo(withTarget: self) { center in
                    Task { @MainActor in center.undo(number: number) }
                }
                undoManager.setActionName(view.pill?.text ?? "")
            }
        }
        if view.pill?.endsAtMs == nil { timer?.cancel(); timer = nil }
        for effect in effects {
            switch effect {
            case .putBack(let data):
                switch data {
                case .library(let before, let guids):
                    library?.restore(before)
                    DownloadModel.shared.keep(guids)
                case .download(let guids, let stoppedTracks):
                    DownloadModel.shared.keep(guids)
                    if !stoppedTracks.isEmpty { DownloadModel.shared.enqueue(stoppedTracks) }
                case .playlists(let before, let reopen):
                    if playlists?.restore(before) == true {
                        reopenPlaylist = reopen
                    } else if let removal {
                        removed(removal, undo: data)
                    }
                case .station(let deletion):
                    Task {
                        await StationsModel.shared.send(.restore(deletion: deletion))
                        stationRestored?()
                    }
                case .upNext(let items): player?.restoreUpNext(items)
                case .heard(let rowId): library?.send(.undoMarkHeard(rowId: rowId))
                case .addition(let number, _): undoAddition(number)
                case .playlistEntries(let added):
                    playlists?.change(.remove(playlistId: added.playlistID, entryIds: added.entryIDs))
                case .addedToUpNext(let ids): player?.removeAdded(ids)
                }
            case .discard(let data): DownloadModel.shared.commit(data.downloadGuids)
            case .announce(let text): UIAccessibility.post(notification: .announcement, argument: text)
            case .schedule(let atMs):
                timer?.cancel()
                timer = Task { @MainActor [weak self] in
                    let now = Self.nowMs
                    do { try await Task.sleep(for: .milliseconds(atMs > now ? atMs - now : 0)) }
                    catch { return }
                    guard let self else { return }
                    self.apply(self.pills.clock(nowMs: Self.nowMs))
                }
            }
        }
    }
}
#endif
