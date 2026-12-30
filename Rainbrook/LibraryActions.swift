#if os(iOS)
import Foundation
import Combine
import UIKit
import MusicIndexFFI
import RainbrookCore

@MainActor
func performLibraryAction(
    _ action: MoreAction, release: LibraryRelease?, tracks: [LibraryTrack], titles: [String],
    unit: CountUnit, library: LibraryModel, downloads: DownloadModel,
    undoCenter: UndoCenter, artistFeedGuids: Set<String> = [], removedItem: RemovedItem = .download,
    selected: Int? = nil
) {
    let before = library.contents
    var tracks = tracks
    var selected = selected
    if action == .download {
        // musicindex ADR 0164 R-EXPLICIT-3 item 7: a blocked track does not download. A release keeps each track in the
        // Library, and the download model starts no job for a blocked track.
        let blocks = tracks.compactMap { playBlock(isExplicit: $0.isExplicit) }
        if let reason = blocks.first {
            guard blocks.count < tracks.count else { undoCenter.notice(reason); return }
            if release == nil {
                tracks.removeAll { playBlock(isExplicit: $0.isExplicit) != nil }
                selected = selected.map { max(tracks.count, $0 - blocks.count) }
            }
        }
    }
    switch action {
    case .addToLibrary, .download:
        let addition = LibraryAddition(release: release, tracks: tracks, isDownload: action == .download, selected: selected)
        let number = undoCenter.nextNumber()
        let changed = library.change(events: addition.libraryEvents(number: number))
        guard library.error == nil else { return }
        let automatic = action == .addToLibrary && DownloadWhatYouAddSetting().isEnabled
        downloads.add(addition, number: number, starts: action == .download || (automatic && changed))
        let result = addition.result(inLibrary: library.batchCount(number: number),
                                     downloads: downloads.batchCount(number: number))
        if addition.isBatch, result.added > 0 {
            // The addition pill covers the pill of a removal, which comes back (musicindex ADR 0174 R-NOTICE-6 item 11).
            undoCenter.added(result, number: number, undo: .addition(number: number, changedLibrary: changed))
        } else {
            undoCenter.action()
        }
    case .removeFromLibrary:
        var events: [LibraryEvent] = []
        if let release {
            events = [.removeRelease(feedGuid: release.feedGuid)]
        } else if unit == .artist {
            events = before.releases.filter { artistFeedGuids.contains($0.feedGuid) }.map { .removeRelease(feedGuid: $0.feedGuid) }
            events += before.singleTracks.filter { artistFeedGuids.contains($0.feedGuid) }.map { .removeTrack(trackGuid: $0.trackGuid) }
        } else if unit == .release {
            events = Set(tracks.map(\.feedGuid)).map { .removeRelease(feedGuid: $0) }
        } else {
            events = tracks.map { .removeTrack(trackGuid: $0.trackGuid) }
        }
        let changed = library.change(events: events)
        guard library.error == nil, changed else { return }
        let removed = Set(before.allTracks.map(\.trackGuid)).subtracting(library.contents.allTracks.map(\.trackGuid))
        let guids = Set(removed.filter { downloads.hasDownload($0) })
        downloads.markForDeletion(guids)
        let item: RemovedItem = unit == .artist ? .artist : unit == .release ? .release : .track
        undoCenter.removed(Removal(item: item, title: titles.first ?? "", count: UInt32(clamping: titles.count)),
                           undo: .library(before: before, downloads: guids))
    case .removeDownload:
        var stoppedTracks: [LibraryTrack] = []
        var stoppedGuids: Set<String> = []
        var guids: Set<String> = []
        for track in tracks {
            let guid = track.trackGuid
            switch downloads.state(trackGuid: guid, library: library) {
            case .queued, .downloading:
                if stoppedGuids.insert(guid).inserted { stoppedTracks.append(track) }
            default:
                if downloads.hasDownload(guid) { guids.insert(guid) }
            }
        }
        let count = guids.count + stoppedGuids.count
        guard count > 0 else { return }
        downloads.markForDeletion(guids)
        if !stoppedGuids.isEmpty { downloads.stop(stoppedGuids) }
        let title = tracks.first { guids.contains($0.trackGuid) || stoppedGuids.contains($0.trackGuid) }?.title ?? ""
        undoCenter.removed(Removal(item: removedItem, title: title, count: UInt32(clamping: count)),
                           undo: .download(trackGuids: guids, stoppedTracks: stoppedTracks))
    default: break
    }
}

@MainActor
func performLibraryTrackRowAction(
    _ action: TrackRowAction, track: LibraryTrack, anchorID: String,
    actions: LibraryRowActions?, client: MusicIndexClient, library: LibraryModel,
    downloads: DownloadModel, undoCenter: UndoCenter, perform: (MoreAction) -> Void
) {
    if action == .addToLibrary {
        actions?.add(.tracks(tracks: [track]), anchorID: anchorID, client: client,
                     library: library, downloads: downloads, undoCenter: undoCenter)
    } else if action == .copyRssUrl {
        UIPasteboard.general.string = LibraryMoreItem(track: track, anchorID: anchorID).copyURL
    } else if let mapped = MoreAction(action) {
        perform(mapped)
    }
}

/// The track that the Library or a personal playlist keeps.
@MainActor
func keptTrack(_ trackGuid: String, library: LibraryModel, playlists: PersonalPlaylistsModel) -> LibraryTrack? {
    library.contents.allTracks.first { $0.trackGuid == trackGuid }
        ?? playlists.contents.playlists.lazy.flatMap(\.entries).map(\.track).first { $0.trackGuid == trackGuid }
}

/// Does a Library, playlist or download action for a track that the phone can keep or not keep. A track that the phone
/// does not keep reads its page first.
@MainActor
func performTrackAction(
    _ action: TrackRowAction, trackGuid: String, addTarget: LibraryAddTarget, anchorID: String,
    actions: LibraryRowActions, client: MusicIndexClient, library: LibraryModel, playlists: PersonalPlaylistsModel,
    downloads: DownloadModel, undoCenter: UndoCenter
) {
    if let track = keptTrack(trackGuid, library: library, playlists: playlists) {
        performLibraryTrackRowAction(
            action, track: track, anchorID: anchorID, actions: actions, client: client,
            library: library, downloads: downloads, undoCenter: undoCenter
        ) { mapped in
            actions.perform(mapped, item: LibraryMoreItem(track: track, anchorID: anchorID),
                            library: library, downloads: downloads, undoCenter: undoCenter)
        }
    } else if action == .addToPlaylist {
        actions.addToPlaylist(addTarget, anchorID: anchorID, client: client, library: library, undoCenter: undoCenter)
    } else if action == .addToLibrary || action == .download {
        actions.add(addTarget, anchorID: anchorID, client: client, library: library,
                    downloads: downloads, undoCenter: undoCenter, download: action == .download)
    }
}

/// The release or the track of a row for its **More** sheet (ADR 0044 items 15 and 45).
struct LibraryMoreItem: Identifiable {
    let anchorID: String
    let title: String
    let release: LibraryRelease?
    let tracks: [LibraryTrack]
    /// The number of tracks that the person selected. The app can fail to read some of them.
    let selected: Int

    var id: String { anchorID }
    var copyURL: String? {
        guard case .privateFeed(let source) = release?.librarySource ?? tracks.first?.librarySource else { return nil }
        return source.url
    }

    var reportSubject: ReportSubject? {
        if let release {
            guard !release.isPrivate else { return nil }
            return .feed(group: release.group, title: title, feedGuid: release.feedGuid)
        }
        return tracks.count == 1 ? tracks.first?.reportSubject : nil
    }

    init(release: LibraryRelease, anchorID: String) {
        self.anchorID = anchorID
        title = release.title
        self.release = release
        tracks = release.tracks
        selected = tracks.count
    }

    init(track: LibraryTrack, anchorID: String) {
        self.anchorID = anchorID
        title = track.title
        release = nil
        tracks = [track]
        selected = 1
    }

    init(items: LibraryAddItems, anchorID: String, selected: Int? = nil) {
        self.anchorID = anchorID
        switch items {
        case .release(let value):
            title = value.title
            release = value
            tracks = value.tracks
        case .tracks(let values):
            title = values.first?.title ?? ""
            release = nil
            tracks = values
        }
        self.selected = selected ?? tracks.count
    }
}

@MainActor
func performMoreAction(_ action: MoreAction, item: LibraryMoreItem, player: RadioPlayer,
                       library: LibraryModel, downloads: DownloadModel, undoCenter: UndoCenter) {
    if action == .playNext || action == .addToQueue {
        addToUpNext(action, items: item.tracks.map(\.queueItem), player: player, undoCenter: undoCenter)
    } else {
        performLibraryAction(action, release: item.release, tracks: item.tracks, titles: [item.title],
                             unit: item.release == nil ? .track : .release,
                             library: library, downloads: downloads, undoCenter: undoCenter)
    }
}

@MainActor
func addToLibrary(target: LibraryAddTarget, client: MusicIndexClient,
                  library: LibraryModel, downloads: DownloadModel, undoCenter: UndoCenter,
                  download: Bool = false, selected: Int? = nil) async throws {
    let items = try await client.libraryItems(for: target)
    try Task.checkCancellation()
    let release: LibraryRelease?
    let tracks: [LibraryTrack]
    switch items {
    case .release(let value): release = value; tracks = value.tracks
    case .tracks(let values): release = nil; tracks = values
    }
    performLibraryAction(download ? .download : .addToLibrary, release: release, tracks: tracks,
                         titles: release.map { [$0.title] } ?? tracks.map(\.title),
                         unit: release == nil ? .track : .release,
                         library: library, downloads: downloads, undoCenter: undoCenter, selected: selected)
    if let error = library.error { throw NSError(domain: error, code: 1) }
}

@MainActor
final class LibraryRowActions: ObservableObject {
    struct Failure: Equatable {
        let anchorID: String
        let text: String
    }
    let player: RadioPlayer
    @Published var failure: Failure?
    @Published var playlistItem: LibraryMoreItem?
    private var operations: [String: Task<Void, Never>] = [:]

    init(player: RadioPlayer) { self.player = player }

    func perform(_ action: MoreAction, item: LibraryMoreItem, library: LibraryModel,
                 downloads: DownloadModel, undoCenter: UndoCenter) {
        failure = nil
        if action == .addToPlaylist { playlistItem = item; return }
        performMoreAction(action, item: item, player: player, library: library, downloads: downloads, undoCenter: undoCenter)
        if let error = library.error { failure = Failure(anchorID: item.anchorID, text: error) }
    }

    func add(_ target: LibraryAddTarget, anchorID: String, client: MusicIndexClient,
             library: LibraryModel, downloads: DownloadModel, undoCenter: UndoCenter, download: Bool = false) {
        start(anchorID: anchorID, key: anchorID, message: { library.error }) {
            try await addToLibrary(target: target, client: client, library: library,
                                   downloads: downloads, undoCenter: undoCenter, download: download)
        }
    }

    /// Opens the playlist sheet for an item that the phone does not keep. It reads the tracks first.
    func addToPlaylist(_ target: LibraryAddTarget, anchorID: String, client: MusicIndexClient, library: LibraryModel, undoCenter: UndoCenter) {
        undoCenter.action()
        start(anchorID: anchorID, key: anchorID, message: { nil }) { [weak self] in
            let items = try await client.libraryItems(for: target)
            try Task.checkCancellation()
            self?.playlistItem = LibraryMoreItem(items: items, anchorID: anchorID)
        }
    }

    /// Reads an item that the phone does not keep, then uses it. `use` gives the text of a failure or `nil`.
    func read(_ target: LibraryAddTarget, anchorID: String, client: MusicIndexClient, library: LibraryModel,
              use: @escaping @MainActor (LibraryAddItems) -> String?) {
        start(anchorID: anchorID, key: anchorID, message: { nil }) { [weak self] in
            let items = try await client.libraryItems(for: target)
            try Task.checkCancellation()
            if let text = use(items) { self?.failure = Failure(anchorID: anchorID, text: text) }
        }
    }

    /// Does **Add to Playlist**, **Add to Library** or **Download** for the items that the crate gives (musicindex ADR 0171
    /// R-QUEUESELECT-3 item 5). It reads each track that the phone does not keep, and continues without a track that it
    /// cannot use. The text of the addition pill gives the number of tracks that it added. `selected` is the number of rows
    /// that the person selected, because the crate gives only the items that the action can use.
    func batch(_ action: MoreAction, items: [QueueItem], selected: Int, anchorID: String, client: MusicIndexClient,
               library: LibraryModel, playlists: PersonalPlaylistsModel, downloads: DownloadModel, undoCenter: UndoCenter) {
        // The screen can have one playlist sheet, so a new batch for it stops the earlier one. Each other batch runs to its
        // end, also when the screen closes.
        let key = action == .addToPlaylist ? "\(anchorID) playlist" : nil
        if let key {
            operations.removeValue(forKey: key)?.cancel()
            undoCenter.action()
        }
        start(anchorID: anchorID, key: key, message: { library.error }) { [weak self] in
            let batch = items.map {
                LibraryBatchItem(item: $0.feedPageItem,
                                 kept: keptTrack($0.trackGuid, library: library, playlists: playlists))
            }
            let tracks = try await client.libraryBatchTracks(for: batch).tracks
            if tracks.isEmpty { return }
            if action == .addToPlaylist {
                self?.playlistItem = LibraryMoreItem(items: .tracks(tracks: tracks), anchorID: anchorID,
                                                     selected: selected)
                return
            }
            performLibraryAction(action, release: nil, tracks: tracks, titles: tracks.map(\.title), unit: .track,
                                 library: library, downloads: downloads, undoCenter: undoCenter, selected: selected)
            if let error = library.error { throw NSError(domain: error, code: 1) }
        }
    }

    /// `cancel` stops an operation that has a key.
    private func start(anchorID: String, key: String?, message: @escaping @MainActor () -> String?,
                       operation: @escaping @MainActor () async throws -> Void) {
        if let key, operations[key] != nil { return }
        failure = nil
        let task = Task { @MainActor in
            // A cancelled operation is no longer in the list. Its key can have a new operation.
            defer { if let key, !Task.isCancelled { operations.removeValue(forKey: key) } }
            do { try await operation() } catch {
                if !Task.isCancelled {
                    failure = Failure(anchorID: anchorID, text: message() ?? appText("musicindex is not available"))
                }
            }
        }
        if let key { operations[key] = task }
    }

    func cancel() {
        for operation in operations.values { operation.cancel() }
        operations.removeAll()
    }
}
#endif
