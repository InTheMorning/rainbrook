import MusicIndexFFI

/// The glyph of each row of the ⋯ menu of a page (musicindex ADR 0166 R-PAGEHEADER-1 item 3). An action of a track row
/// keeps the glyph of the slide button (musicindex ADR 0154 R-SLIDEICON-2).
public enum PageMenuGlyph {
    public static let copyURL = SlideGlyph.forAction(.copyRssUrl).symbol
    public static let removeFromLibrary = SlideGlyph.forAction(.removeFromLibrary).symbol

    public static func symbol(_ item: PageMenuItem) -> String {
        switch item {
        case .playNext: SlideGlyph.forAction(.playNext).symbol
        case .addToQueue: SlideGlyph.forAction(.addToQueue).symbol
        case .download: SlideGlyph.forAction(.download).symbol
        case .removeDownloads: SlideGlyph.forAction(.removeDownload).symbol
        case .addToPlaylist: SlideGlyph.forAction(.addToPlaylist).symbol
        case .report: SlideGlyph.forAction(.report).symbol
        // The menu shows a check mark for a followed artist, so the glyph does not change.
        case .follow: FollowControl.symbolName(isFollowing: false)
        case .autoBoost: "bolt.heart"
        case .supportLinks: "link"
        case .select: "checkmark.circle"
        case .reverseOrder: "arrow.up.arrow.down"
        case .share: "square.and.arrow.up"
        }
    }
}
