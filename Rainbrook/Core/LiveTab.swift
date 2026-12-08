import Foundation
import MusicIndexFFI

/// The platform types for the Live tab (musicindex ADR 0125).
public enum LiveTab {
    public static func needsFollow(_ list: FollowList) -> Bool { list.follows.isEmpty }
}

extension LiveTabRow: Identifiable {
    public var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
    public var streamURL: URL? { streamUrl.flatMap(URL.init(string:)) }
}

extension RecentFeedRow: Identifiable {
    public var imageURL: URL? { imageUrl.flatMap(URL.init(string:)) }
}
