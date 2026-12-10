import Foundation

public enum CoverSource: Sendable, Hashable {
    case index, privateFeed, relay
}

public struct Cover: Sendable, Hashable {
    public let url: URL
    public let source: CoverSource

    public init?(_ url: URL?, source: CoverSource) {
        guard let url else { return nil }
        self.url = url
        self.source = source
    }
}

public enum CoverSide {
    public static let all = [192, 512, 768, 1024]
    public static let glow = 192
    /// The player decode of ADR 0015 needs the largest download.
    public static let player = 1024

    public static func side(forPixels pixels: Double) -> Int {
        all.first { Double($0) >= pixels } ?? 1024
    }

    public static func decodedLongestEdge(width: Int, height: Int, side: Int) -> Int {
        guard width > 0, height > 0 else { return side }
        let longest = max(width, height)
        let scaled = Double(side) * Double(longest) / Double(min(width, height))
        return Int(min(Double(min(1024, longest)), max(0, scaled.rounded(.up))))
    }
}

public struct CoverRequest: Sendable, Hashable {
    public let cover: Cover
    public let side: Int

    public init(cover: Cover, side: Int) {
        self.cover = cover
        self.side = side
    }

    /// ADR 0049 rule 2: selects the download address for each source.
    public var downloadURL: URL { cover.url }
}
