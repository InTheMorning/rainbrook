import MusicIndexFFI

/// The glyphs and slide colors of a track row (musicindex ADR 0154 R-SLIDEICON-1).
public struct SlideGlyph {
    public let symbol: String
    public let tint: ColorTokens.Pair?

    public static let blue = ColorTokens.Pair(dark: "#0A84FF", light: "#0A84FF")

    public static func forAction(_ action: TrackRowAction) -> Self {
        let removalGray = "#636366"
        switch action {
        case .playNext: return Self("text.line.first.and.arrowtriangle.forward", hex: "#BF5AF2")
        case .addToQueue: return Self("text.line.last.and.arrowtriangle.forward", hex: "#C45F00")
        case .download: return Self("arrow.down.to.line", tint: blue)
        case .markHeard: return Self("ear", hex: removalGray)
        case .addToLibrary: return Self("plus", hex: "#248A3D")
        case .removeDownload: return Self("icloud.slash", hex: removalGray)
        case .removeFromLibrary: return Self("minus", hex: removalGray)
        case .removeFromPlaylist, .removeFromUpNext: return Self("trash", hex: "#FF453A")
        case .addToPlaylist: return Self("text.badge.plus")
        case .copyRssUrl: return Self("doc.on.doc")
        case .information: return Self("info.circle")
        case .report: return Self("exclamationmark.bubble")
        }
    }

    private init(_ symbol: String, hex: String? = nil) {
        self.init(symbol, tint: hex.map { ColorTokens.Pair(dark: $0, light: $0) })
    }

    private init(_ symbol: String, tint: ColorTokens.Pair?) {
        self.symbol = symbol
        self.tint = tint
    }
}
