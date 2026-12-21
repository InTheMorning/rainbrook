import Foundation
import MusicIndexFFI

/// The unit of a selection count (ADR 0044 item 48).
public enum ActionUnit: Sendable { case track, release, artist }

public enum ActionMessageText {
    public static func count(_ count: Int, unit: ActionUnit) -> String {
        let word: String
        switch unit {
        case .track: word = "track"
        case .release: word = "release"
        case .artist: word = "artist"
        }
        return boostCountText(count: Int64(count), singular: word, plural: word + "s")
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

        public var downloadGuids: Set<String> {
            switch self {
            case .library(_, let guids), .download(let guids, _): guids
            default: []
            }
        }
    }
}
