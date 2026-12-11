#if os(iOS)
import Foundation
import Combine
import RainbrookCore

@MainActor
func libraryActionMessage(
    _ action: MoreAction, release: LibraryRelease?, tracks: [LibraryTrack], titles: [String],
    unit: ActionUnit, anchorID: String?, library: LibraryModel, downloads: DownloadModel,
    artistFeedGuids: Set<String> = []
) -> ActionMessage? {
    let before = library.contents
    let name = ActionMessageText.name(titles: titles, unit: unit)
    switch action {
    case .addToLibrary, .download, .removeFromLibrary:
        let removing = action == .removeFromLibrary
        var events: [LibraryEvent] = []
        if let release {
            events = [removing ? .removeRelease(feedGuid: release.feedGuid) : .addRelease(release: release)]
        } else if removing, unit == .artist {
            events = before.releases.filter { artistFeedGuids.contains($0.feedGuid) }.map { .removeRelease(feedGuid: $0.feedGuid) }
            events += before.singleTracks.filter { artistFeedGuids.contains($0.feedGuid) }.map { .removeTrack(trackGuid: $0.trackGuid) }
        } else if removing, unit == .release {
            events = Set(tracks.map(\.feedGuid)).map { .removeRelease(feedGuid: $0) }
        } else {
            events = tracks.map { removing ? .removeTrack(trackGuid: $0.trackGuid) : .addTrack(track: $0) }
        }
        let changed = library.change(titles: titles, unit: unit, anchorID: anchorID, removing: removing, events: events)
        // ADR 0044 item 47: a Library write error prevents a download.
        guard library.error == nil else { return nil }
        if removing {
            guard changed != nil else { return nil }
            let removed = Set(before.allTracks.map(\.trackGuid)).subtracting(library.contents.allTracks.map(\.trackGuid))
            let deletions = Set(removed.filter { downloads.hasDownload($0) })
            downloads.markForDeletion(deletions)
            return ActionMessage(anchorID: anchorID, text: ActionMessageText.removedFromLibrary(name),
                                 undo: .library(before: before), deleteOnClear: deletions)
        }
        let automatic = action == .addToLibrary && DownloadWhatYouAddSetting().isEnabled
        if action == .download || (automatic && changed != nil) {
            let guids = downloads.enqueue(tracks)
            guard changed != nil || !guids.isEmpty else { return nil }
            let text = automatic ? ActionMessageText.addedToLibraryDownloading(name) : ActionMessageText.downloading(name)
            return ActionMessage(anchorID: anchorID, text: text, undo: .download(before: before, trackGuids: guids))
        }
        return changed
    case .removeDownload:
        let guids = Set(tracks.map(\.trackGuid).filter { downloads.hasDownload($0) })
        guard !guids.isEmpty else { return nil }
        downloads.markForDeletion(guids)
        return ActionMessage(anchorID: anchorID, text: ActionMessageText.removedDownload(name),
                             undo: .keepDownloads, deleteOnClear: guids)
    default: return nil
    }
}

/// The release or the track of a row for its **More** sheet (ADR 0044 items 15 and 45).
struct LibraryMoreItem: Identifiable {
    let anchorID: String
    let title: String
    let release: LibraryRelease?
    let tracks: [LibraryTrack]

    var id: String { anchorID }
    var copyURL: String? {
        guard case .privateFeed(let source) = release?.librarySource ?? tracks.first?.librarySource else { return nil }
        return source.url
    }

    init(release: LibraryRelease, anchorID: String) {
        self.anchorID = anchorID
        title = release.title
        self.release = release
        tracks = release.tracks
    }

    init(track: LibraryTrack, anchorID: String) {
        self.anchorID = anchorID
        title = track.title
        release = nil
        tracks = [track]
    }
}

/// Does an action of the **More** sheet of a row. **Add to Playlist…** opens a sheet, so the caller does it.
@MainActor
func moreActionMessage(_ action: MoreAction, item: LibraryMoreItem, player: RadioPlayer,
                       library: LibraryModel, downloads: DownloadModel) -> ActionMessage? {
    if action == .playNext || action == .addToQueue {
        return queueActionMessage(action, items: item.tracks.map(\.queueItem), titles: item.tracks.map(\.title),
                                  anchorID: item.anchorID, player: player)
    }
    return libraryActionMessage(action, release: item.release, tracks: item.tracks, titles: [item.title],
                                unit: item.release == nil ? .track : .release, anchorID: item.anchorID,
                                library: library, downloads: downloads)
}

/// ADR 0044 item 15: the add from the tap of "Not in Library" on a row.
@MainActor
func addToLibrary(
    target: LibraryAddTarget, anchorID: String, client: MusicIndexClient,
    library: LibraryModel, downloads: DownloadModel
) async throws -> ActionMessage? {
    let items = try await client.libraryItems(for: target)
    try Task.checkCancellation()
    let release: LibraryRelease?
    let tracks: [LibraryTrack]
    switch items {
    case .release(let value): release = value; tracks = value.tracks
    case .tracks(let values): release = nil; tracks = values
    }
    let message = libraryActionMessage(.addToLibrary, release: release, tracks: tracks,
                                      titles: release.map { [$0.title] } ?? tracks.map(\.title),
                                      unit: release == nil ? .track : .release, anchorID: anchorID,
                                      library: library, downloads: downloads)
    if let error = library.error { throw NSError(domain: error, code: 1) }
    return message
}

@MainActor
final class LibraryRowActions: ObservableObject {
    struct Result: Equatable {
        let anchorID: String
        let text: String
        let message: ActionMessage?
    }

    let player: RadioPlayer
    /// An add can end at any time and replace a removal message before a view sees the change. Thus the deletions of
    /// the replaced message start here. A change to nil must not start them: the tap on **Undo** also clears the
    /// message, before its action operates. `commitsDownloadDeletions` starts them after the tap.
    @Published var result: Result? {
        didSet {
            if let replaced = oldValue?.message, let result, replaced != result.message {
                DownloadModel.shared.commit(replaced)
            }
        }
    }
    @Published var playlistItem: LibraryMoreItem?
    private var operations: [String: Task<Void, Never>] = [:]

    init(player: RadioPlayer) { self.player = player }

    func perform(_ action: MoreAction, item: LibraryMoreItem, library: LibraryModel, downloads: DownloadModel) {
        result = nil
        if action == .addToPlaylist {
            playlistItem = item
            return
        }
        if let message = moreActionMessage(action, item: item, player: player, library: library, downloads: downloads) {
            show(message, anchorID: item.anchorID)
        } else if let error = library.error {
            result = Result(anchorID: item.anchorID, text: error, message: nil)
        }
    }

    func show(_ message: ActionMessage, anchorID: String) {
        result = Result(anchorID: anchorID, text: message.text, message: message)
    }

    func add(_ target: LibraryAddTarget, anchorID: String, client: MusicIndexClient,
             library: LibraryModel, downloads: DownloadModel) {
        guard operations[anchorID] == nil else { return }
        result = nil
        operations[anchorID] = Task { @MainActor in
            defer { operations.removeValue(forKey: anchorID) }
            do {
                if let message = try await addToLibrary(target: target, anchorID: anchorID, client: client,
                                                       library: library, downloads: downloads) {
                    show(message, anchorID: anchorID)
                }
            } catch {
                if !Task.isCancelled {
                    result = Result(anchorID: anchorID, text: library.error ?? "musicindex is not available", message: nil)
                }
            }
        }
    }

    func cancel() {
        for operation in operations.values { operation.cancel() }
        operations.removeAll()
    }
}
#endif
