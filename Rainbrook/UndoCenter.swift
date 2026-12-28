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
        PushDriver.shared.model.bellOff = { [weak self] in self?.bellOff(feedGuid: $0) }
    }

    private static var nowMs: UInt64 { UInt64(ProcessInfo.processInfo.systemUptime * 1_000) }

    private var undoTime: UndoPillTime { UIAccessibility.isVoiceOverRunning ? .untilNextAction : .usual }

    func removed(_ removal: Removal, undo: ActionMessage.Undo) {
        apply(pills.removed(removal, undo: undo,
                            time: undoTime, nowMs: Self.nowMs))
    }

    func bellOn(feedGuid: String, title: String) {
        apply(pills.bellOn(feedGuid: feedGuid, title: title, time: undoTime, nowMs: Self.nowMs))
    }

    private func bellOff(feedGuid: String) {
        apply(pills.bellOff(feedGuid: feedGuid, nowMs: Self.nowMs))
    }

    func addedToUpNext(place: UpNextPlace, tracks: Int) {
        apply(pills.addedToUpNext(place: place, tracks: UInt32(clamping: tracks), nowMs: Self.nowMs))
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
                    if !stoppedTracks.isEmpty { _ = DownloadModel.shared.enqueue(stoppedTracks) }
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
                case .bell(let feedGuid):
                    Task {
                        await PushDriver.shared.model.undoBell(feedGuid: feedGuid)
                    }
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
