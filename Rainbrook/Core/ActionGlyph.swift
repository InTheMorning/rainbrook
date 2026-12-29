/// The glyph of an action on a slide button, in a menu and in the selection bar (musicindex ADR 0154).
public enum ActionGlyph: Hashable, Sendable {
    case symbol(String)
    /// An SF Symbol with a drawn slash. SF Symbols has no slash form of these symbols. The slash moves to the top right by
    /// `shift`, a part of the symbol size, so that it does not cover the part that identifies the symbol.
    case slashed(String, shift: Double)
    /// The action has only its text.
    case text
}

/// Each removal and its glyph, for all surfaces (operator decision, 2026-12-29). A removal shows the place that the item
/// leaves, with a slash. An action that deletes the item itself has only its text.
public enum RemovalAction: Hashable, Sendable {
    case fromPlaylist
    case fromQueue
    /// The Library is the only location of a private feed URL. The removal of one private track also deletes its release.
    case fromLibrary(isPrivate: Bool)
    case download
    case deletePlaylist
    case deleteStation

    public var glyph: ActionGlyph {
        switch self {
        case .fromPlaylist: .slashed("music.note.list", shift: 0.06)
        case .fromQueue: .slashed("list.bullet", shift: 0.06)
        case .fromLibrary(isPrivate: false): .slashed("square.stack", shift: 0)
        case .download: .slashed("arrow.down.to.line", shift: 0.1)
        case .fromLibrary(isPrivate: true), .deletePlaylist, .deleteStation: .text
        }
    }
}
