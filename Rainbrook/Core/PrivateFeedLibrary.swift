import Foundation
import MusicIndexFFI

public enum LibrarySource: Decodable, Hashable, Sendable {
    case index
    case privateFeed(StoredPrivateFeedSource)
}

/// The stored source fields for the feed URL on the clipboard.
public struct StoredPrivateFeedSource: Decodable, Hashable, Sendable {
    public var url: String
}

extension LibraryTrack {
    public var isPrivate: Bool { (try? privateTrackRow(track: self, language: appLanguage).isPrivate) == true }
}

extension LibraryRelease {
    public var isPrivate: Bool { (try? privateReleaseRow(release: self, language: appLanguage).isPrivate) == true }
}
