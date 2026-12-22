import Foundation
import MusicIndexFFI

public enum CoverSource: Sendable, Hashable {
    case index, privateFeed, relay
}

public struct Cover: Sendable, Hashable {
    public let address: String
    public let url: URL
    public let source: CoverSource

    public init?(_ address: String?, source: CoverSource) {
        guard let address, let url = URL(string: address.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme != nil else { return nil }
        self.address = address
        self.url = url
        self.source = source
    }

    public static func == (lhs: Cover, rhs: Cover) -> Bool {
        lhs.source == rhs.source && lhs.address.utf8.elementsEqual(rhs.address.utf8)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(source)
        hasher.combine(address)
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
    public enum Kind: Sendable, Hashable { case original, copy }

    public let cover: Cover
    public let side: Int
    public let kind: Kind

    public init(cover: Cover, side: Int, kind: Kind = .original) {
        self.cover = cover
        self.side = side
        self.kind = kind
    }

    public var copy: CoverRequest? {
        guard cover.source == .index else { return nil }
        return CoverRequest(cover: cover, side: side <= 192 ? 192 : 512, kind: .copy)
    }

    public func downloadURL(imageCache: String?) -> URL? {
        guard kind == .copy else { return cover.url }
        guard cover.source == .index, let imageCache,
              let address = try? coverAddress(base: imageCache, coverUrl: cover.address,
                                              side: side <= 192 ? .px192 : .px512) else { return nil }
        return URL(string: address)
    }
}
