import Foundation
import MusicIndexFFI

/// The platform types for the Live tab (musicindex ADR 0125).
public enum LiveTab {
    public static func needsFollow(_ list: [Follow]) -> Bool { list.isEmpty }
}

extension LiveTabRow: Identifiable {
    public var streamURL: URL? { streamUrl.flatMap(URL.init(string:)) }
    /// The feed title, or nil when the feed has no title or an empty title.
    public var showName: String? {
        feedTitle.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
    }
}

extension RecentFeedRow: Identifiable {}
