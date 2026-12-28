import Foundation
import MusicIndexFFI

public enum ActionMessageText {
    /// The count of a selection or of a list (ADR 0044 item 48).
    public static func count(_ count: Int, unit: CountUnit) -> String {
        boostCountText(count: Int64(count), unit: unit, language: appLanguage)
    }
}

/// The entries that one action added to a personal playlist.
public struct AddedPlaylistEntries: Equatable, Sendable {
    public let playlistID: String
    public let name: String
    public let entryIDs: [String]

    public init(playlistID: String, name: String, entryIDs: [String]) {
        self.playlistID = playlistID
        self.name = name
        self.entryIDs = entryIDs
    }
}

/// The app data for one pending undo (musicindex ADR 0174).
public enum ActionMessage {
    public enum Undo: Equatable, Sendable {
        case playlists(before: PlaylistsSnapshot, reopen: String?)
        case library(before: MusicIndexFFI.LibraryView, downloads: Set<String>)
        case download(trackGuids: Set<String>, stoppedTracks: [LibraryTrack] = [])
        case station(StationDeletion)
        case upNext([IndexedQueueItem])
        case heard(rowId: String)
        /// The Library batch and the download batch with this undo number. `changedLibrary` is false when the Library had
        /// each item, with the same content.
        case addition(number: UInt64, changedLibrary: Bool = true)
        case playlistEntries(AddedPlaylistEntries)
        case addedToUpNext(ids: [String])

        public var downloadGuids: Set<String> {
            switch self {
            case .library(_, let guids), .download(let guids, _): guids
            default: []
            }
        }
    }
}
