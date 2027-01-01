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

    /// The crate stores a private episode in the music group. Its stored word tells its type.
    public var isEpisode: Bool { group == .podcast || (typeWord == "Episode" && isPrivate) }
}

extension LibraryRelease {
    public var isPrivate: Bool { (try? privateReleaseRow(release: self, language: appLanguage).isPrivate) == true }

    /// The crate stores a private show in the music group. Its stored word tells its type.
    public var isShow: Bool { group == .podcast || (typeWord == "Show" && isPrivate) }
}
