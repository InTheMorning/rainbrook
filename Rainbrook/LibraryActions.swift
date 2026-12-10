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

    @Published var result: Result?
    private var operations: [String: Task<Void, Never>] = [:]

    func add(_ target: LibraryAddTarget, anchorID: String, client: MusicIndexClient,
             library: LibraryModel, downloads: DownloadModel) {
        guard operations[anchorID] == nil else { return }
        result = nil
        operations[anchorID] = Task { @MainActor in
            defer { operations.removeValue(forKey: anchorID) }
            do {
                if let message = try await addToLibrary(target: target, anchorID: anchorID, client: client,
                                                       library: library, downloads: downloads) {
                    result = Result(anchorID: anchorID, text: message.text, message: message)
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
