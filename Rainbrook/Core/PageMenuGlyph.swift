import MusicIndexFFI

/// The glyph of each row of the ⋯ menu of a page (musicindex ADR 0166 R-PAGEHEADER-1 item 3). An action of a track row
/// keeps the glyph of the slide button (musicindex ADR 0154 R-SLIDEICON-2).
public enum PageMenuGlyph {
    public static let copyURL = trackGlyph(.copyRssUrl)
    /// The row of a private release page.
    public static let removePrivateFromLibrary = RemovalAction.fromLibrary(isPrivate: true).glyph

    public static func glyph(_ item: PageMenuItem) -> ActionGlyph {
        switch item {
        case .playNext: trackGlyph(.playNext)
        case .addToQueue: trackGlyph(.addToQueue)
        case .addToLibrary: trackGlyph(.addToLibrary)
        case .removeFromLibrary: RemovalAction.fromLibrary(isPrivate: false).glyph
        case .download: trackGlyph(.download)
        case .stopDownloads: .symbol("stop.fill")
        case .removeDownloads: RemovalAction.download.glyph
        case .addToPlaylist: trackGlyph(.addToPlaylist)
        case .report: trackGlyph(.report)
        // The menu shows a check mark for a followed artist, so the glyph does not change.
        case .follow: .symbol(FollowControl.symbolName(isFollowing: false))
        case .autoBoost: .symbol("bolt.heart")
        case .supportLinks: .symbol("link")
        case .select: .symbol("checkmark.circle")
        case .reverseOrder: .symbol("arrow.up.arrow.down")
        case .share: .symbol("square.and.arrow.up")
        }
    }

    private static func trackGlyph(_ action: TrackRowAction) -> ActionGlyph {
        SlideGlyph.forAction(action, isPrivate: false).glyph
    }
}
