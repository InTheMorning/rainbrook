import MusicIndexFFI

/// The glyphs and slide colors of a track row (musicindex ADR 0154 R-SLIDEICON-1).
public struct SlideGlyph {
    public let glyph: ActionGlyph
    public let tint: ColorTokens.Pair?

    public static let blue = ColorTokens.Pair(dark: "#0A84FF", light: "#0A84FF")
    public static let playNextSymbol = "text.line.first.and.arrowtriangle.forward"
    public static let addToQueueSymbol = "text.line.last.and.arrowtriangle.forward"

    /// `isPrivate` is true for a track of a private feed.
    public static func forAction(_ action: TrackRowAction, isPrivate: Bool) -> Self {
        let removalGray = "#636366", removalRed = "#FF453A"
        switch action {
        case .playNext: return Self(.symbol(playNextSymbol), hex: "#BF5AF2")
        case .addToQueue: return Self(.symbol(addToQueueSymbol), hex: "#C45F00")
        case .download: return Self(.symbol("arrow.down.to.line"), tint: blue)
        case .markHeard: return Self(.symbol("ear"), hex: removalGray)
        case .addToLibrary: return Self(.symbol("plus"), hex: "#248A3D")
        case .removeDownload: return Self(RemovalAction.download.glyph, hex: removalGray)
        case .removeFromLibrary: return Self(RemovalAction.fromLibrary(isPrivate: isPrivate).glyph, hex: removalGray)
        case .removeFromPlaylist: return Self(RemovalAction.fromPlaylist.glyph, hex: removalRed)
        case .removeFromUpNext: return Self(RemovalAction.fromQueue.glyph, hex: removalRed)
        case .addToPlaylist: return Self(.symbol("text.badge.plus"))
        case .copyRssUrl: return Self(.symbol("doc.on.doc"))
        case .information: return Self(.symbol("info.circle"))
        case .report: return Self(.symbol("exclamationmark.bubble"))
        }
    }

    private init(_ glyph: ActionGlyph, hex: String? = nil) {
        self.init(glyph, tint: hex.map { ColorTokens.Pair(dark: $0, light: $0) })
    }

    private init(_ glyph: ActionGlyph, tint: ColorTokens.Pair?) {
        self.glyph = glyph
        self.tint = tint
    }
}
