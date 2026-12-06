#if os(iOS)
import Foundation
#if SWIFT_PACKAGE
import RainbrookCore
#endif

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
        var libraryChangeNeeded = false
        let changed = library.change(titles: titles, unit: unit, anchorID: anchorID, removing: removing) { contents in
            if let release {
                if removing { contents.removeRelease(feedGuid: release.feedGuid) }
                else { contents.add(release) }
            } else if removing, unit == .artist {
                let feeds = artistFeedGuids
                contents.releases.removeAll { feeds.contains($0.feedGuid) }
                contents.singleTracks.removeAll { feeds.contains($0.feedGuid) }
            } else if removing, unit == .release {
                for guid in Set(tracks.map(\.feedGuid)) { contents.removeRelease(feedGuid: guid) }
            } else {
                for track in tracks {
                    if removing { contents.removeTrack(trackGuid: track.trackGuid) }
                    else { contents.add(track) }
                }
            }
            libraryChangeNeeded = contents != before
        }
        // ADR 0044 item 47: a Library write error prevents a download.
        guard !libraryChangeNeeded || changed != nil else { return nil }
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
#endif
