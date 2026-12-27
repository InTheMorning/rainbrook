import Foundation
import MusicIndexFFI

public enum ActionMessageText {
    /// The count of a selection or of a list (ADR 0044 item 48).
    public static func count(_ count: Int, unit: CountUnit) -> String {
        boostCountText(count: Int64(count), unit: unit, language: appLanguage)
    }
}

/// The app data for one pending undo (musicindex ADR 0139).
public enum ActionMessage {
    public enum Undo: Equatable, Sendable {
        case playlists(before: PlaylistsSnapshot, reopen: String?)
        case library(before: MusicIndexFFI.LibraryView, downloads: Set<String>)
        case download(trackGuids: Set<String>, stoppedTracks: [LibraryTrack] = [])
        case station(StationDeletion)
        case upNext([IndexedQueueItem])
        case heard(rowId: String)
        case bell(feedGuid: String, group: MediumGroup, title: String)

        public var downloadGuids: Set<String> {
            switch self {
            case .library(_, let guids), .download(let guids, _): guids
            default: []
            }
        }
    }
}
