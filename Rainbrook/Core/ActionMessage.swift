import Foundation
import MusicIndexFFI

/// ADR 0044 item 48: the unit of an action count.
public enum ActionUnit: Sendable { case track, release, artist }

/// ADR 0044 items 47 and 48: the text of Library and queue actions.
public enum ActionMessageText {
    public static func name(titles: [String], unit: ActionUnit) -> String {
        if titles.count == 1 { return "\"\(titles[0])\"" }
        return count(titles.count, unit: unit)
    }

    public static func count(_ count: Int, unit: ActionUnit) -> String {
        let word: String
        switch unit {
        case .track: word = "track"
        case .release: word = "release"
        case .artist: word = "artist"
        }
        return "\(count) \(word)\(count == 1 ? "" : "s")"
    }

    public static func addedToPlaylist(_ name: String, playlist: String) -> String {
        "Added \(name) to \"\(playlist)\"."
    }

    public static func createdPlaylist(_ playlist: String) -> String {
        "Created \"\(playlist)\"."
    }

    public static func moved(_ title: String, position: Int) -> String {
        "Moved \"\(title)\" to position \(position)."
    }

    public static func removedFromPlaylist(_ name: String, playlist: String) -> String {
        "Removed \(name) from \"\(playlist)\"."
    }

    public static func deletedPlaylist(_ playlist: String) -> String {
        "Deleted \"\(playlist)\"."
    }

    public static func addedToLibrary(_ name: String) -> String {
        "Added \(name) to the Library."
    }

    public static func addedToLibraryDownloading(_ name: String) -> String {
        "Added \(name) to the Library. Downloading."
    }

    public static func downloading(_ name: String) -> String {
        "Downloading \(name)."
    }

    public static func removedDownload(_ name: String) -> String {
        "Removed the download of \(name). It stays in the Library."
    }

    public static func removedFromLibrary(_ name: String) -> String {
        "Removed \(name) from the Library."
    }

    public static func playNext(_ name: String, count: Int) -> String {
        count == 1 ? "\(name) plays next." : "\(self.count(count, unit: .track)) play next."
    }

    public static func addedToQueue(_ name: String, count: Int) -> String {
        "Added \(count == 1 ? name : self.count(count, unit: .track)) to Up Next."
    }
}

/// ADR 0048 items 59 to 64: an action message and the data for Undo.
public struct ActionMessage: Equatable, Sendable {
    public enum Undo: Equatable, Sendable {
        case playlists(before: PersonalPlaylists, reopen: UUID?)
        case library(before: MusicIndexFFI.LibraryView)
        case queue(ids: Set<UUID>)
        case download(before: MusicIndexFFI.LibraryView, trackGuids: Set<String>)
        case keepDownloads
    }

    public let anchorID: String?
    public let text: String
    public let undo: Undo
    public let deleteOnClear: Set<String>

    public init(anchorID: String?, text: String, undo: Undo, deleteOnClear: Set<String> = []) {
        self.anchorID = anchorID
        self.text = text
        self.undo = undo
        self.deleteOnClear = deleteOnClear
    }
}

/// ADR 0048 items 60 and 61: a list row or its action message.
public enum ActionRow<Row: Identifiable & Sendable>: Identifiable, Sendable where Row.ID == String {
    case row(Row)
    case message(ActionMessage, Row)

    public var id: String {
        switch self {
        case .row(let row), .message(_, let row): row.id
        }
    }
}

public enum ActionRows {
    public static func rows<Row: Identifiable & Sendable>(
        before: [Row], after: [Row], message: ActionMessage?
    ) -> [ActionRow<Row>] where Row.ID == String {
        var rows = after.map { ActionRow.row($0) }
        guard let message, let anchorID = message.anchorID else { return rows }
        if let index = after.firstIndex(where: { $0.id == anchorID }) {
            rows[index] = .message(message, after[index])
        } else if let index = before.firstIndex(where: { $0.id == anchorID }) {
            // ADR 0048 items 60 and 61: keep the removed anchor before its next remaining row.
            let successors = Set(before.dropFirst(index + 1).map(\.id))
            let insertion = after.firstIndex { successors.contains($0.id) } ?? rows.endIndex
            rows.insert(.message(message, before[index]), at: insertion)
        }
        return rows
    }
}
