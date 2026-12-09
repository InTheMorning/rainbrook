import Foundation
import MusicIndexFFI

/// ADR 0040 items 31 and 32: the shared header values of a browser page.
public enum PageHeader {
    public enum Kind: CaseIterable, Equatable, Sendable {
        case artist, release, publicPlaylist, curator, personalPlaylist
    }

    public enum Action: Equatable, Sendable {
        case play, library, follow, autoBoost, supportLinks, more
    }

    public struct Subtitle: Equatable, Sendable {
        public let text: String
        public let route: BrowserRoute?
    }

    public static func actions(kind: Kind, canPlay: Bool, hasFunding: Bool) -> [Action] {
        var result: [Action] = []
        if canPlay && [.release, .publicPlaylist, .personalPlaylist].contains(kind) { result.append(.play) }
        if kind == .release { result.append(.library) }
        if [.artist, .publicPlaylist, .curator].contains(kind) { result.append(.follow) }
        if kind == .release { result.append(.autoBoost) }
        if hasFunding && kind != .personalPlaylist { result.append(.supportLinks) }
        if [.release, .publicPlaylist, .personalPlaylist].contains(kind) { result.append(.more) }
        return result
    }

    /// A release reads `releaseTypeWord` of the binding (musicindex ADR 0122 R-CLIENT-2). Nil: the release has no
    /// type word (musicindex ADR 0080 R-WORD-1 items 2 and 7).
    public static func typeWord(kind: Kind, releaseKind: String? = nil, trackCount: Int? = nil) -> String? {
        switch kind {
        case .artist: "Artist"
        case .release: releaseTypeWord(medium: "music", releaseKind: releaseKind, trackCount: trackCount.map(Int64.init))
        case .publicPlaylist: "Playlist"
        case .curator: "Curator"
        case .personalPlaylist: "Your playlist · on this iPhone"
        }
    }

    public static func subtitle(kind: Kind, feed: FeedResponse) -> Subtitle? {
        let text: String?
        switch kind {
        case .release: text = feed.releaseArtist
        case .publicPlaylist: text = feed.publisherFeedTitle ?? feed.publisherText
        default: return nil
        }
        guard let text, !text.isEmpty else { return nil }
        let route: BrowserRoute? = feed.publisherFeedGuid.map {
            kind == .release ? .artistPublisher(feedGuid: $0, name: text) : .curator(feedGuid: $0, name: text)
        }
        return Subtitle(text: text, route: route)
    }

    public static func artIsRound(kind: Kind) -> Bool {
        kind == .artist || kind == .curator
    }
}
