import Foundation
import MusicIndexFFI

/// ADR 0048 items 49 to 51: the links and commands of the player info menu.
public enum InfoMenu {
    public struct NowPlaying: Equatable, Sendable {
        public let title: String
        public let feedGuid: String?
        public let websiteURL: URL?
        public let npub: String?
        public let rssURL: URL?
        public let livePageURL: URL?

        public init(title: String, feedGuid: String? = nil, websiteURL: URL? = nil,
                    npub: String? = nil, rssURL: URL? = nil, livePageURL: URL? = nil) {
            self.title = title
            self.feedGuid = feedGuid
            self.websiteURL = websiteURL
            self.npub = npub
            self.rssURL = rssURL
            self.livePageURL = livePageURL
        }

        /// The info of a play with the fields of its feed read. The title stays the track title. No feed gives no
        /// feed fields.
        public init(title: String, feedGuid: String?, feed: PlayFeed?) {
            self.init(title: title, feedGuid: feedGuid, websiteURL: feed?.websiteUrl.flatMap(URL.init(string:)),
                      npub: feed?.npub, rssURL: feed?.feedUrl.flatMap(URL.init(string:)))
        }
    }

    public struct StationInfo: Equatable, Sendable {
        public let name: String
        public let websiteURL: URL?
        public let streamURL: URL

        public init(name: String, websiteURL: URL? = nil, streamURL: URL) {
            self.name = name
            self.websiteURL = websiteURL
            self.streamURL = streamURL
        }
    }

    public enum Action: Equatable, Sendable {
        case open(URL), copy(String), editStation, openRelease(BrowserRoute)
    }

    public struct Entry: Equatable, Sendable {
        public let title: String
        public let action: Action
    }

    public struct Group: Equatable, Sendable {
        public let title: String
        public let entries: [Entry]
    }

    public static func groups(nowPlaying: NowPlaying?, station: StationInfo?,
                              song: TrackActions.Song? = nil, supportLinks: [RelaySupportLink] = []) -> [Group] {
        var groups: [Group] = []
        if let song {
            groups.append(Group(title: "Song: \(song.title)", entries: [
                Entry(title: "Open Release", action: .openRelease(song.route))
            ]))
        }
        if let item = nowPlaying {
            var entries: [Entry] = []
            if let url = item.livePageURL { entries.append(Entry(title: "Open Live Page", action: .open(url))) }
            if let guid = item.feedGuid, !guid.isEmpty {
                var url = URLComponents(string: "https://musicindex.org/")!
                url.fragment = "feed=\(guid)"
                if let url = url.url { entries.append(Entry(title: "Listing on musicindex.org", action: .open(url))) }
            }
            if let url = item.websiteURL, let host = url.host {
                entries.append(Entry(title: "Website: \(host)", action: .open(url)))
            }
            if let npub = item.npub, !npub.isEmpty {
                let url = URL(string: "https://njump.me/")!.appendingPathComponent(npub)
                entries.append(Entry(title: "Nostr", action: .open(url)))
            }
            if let url = item.rssURL {
                entries.append(Entry(title: "RSS feed", action: .open(url)))
                entries.append(Entry(title: "Copy RSS URL", action: .copy(url.absoluteString)))
            }
            if !entries.isEmpty { groups.append(Group(title: "Now playing: \(item.title)", entries: entries)) }
        }
        let links = supportLinks.compactMap { link -> Entry? in
            guard let url = URL(string: link.url), let host = url.host else { return nil }
            return Entry(title: link.label.flatMap { $0.isEmpty ? nil : $0 } ?? host, action: .open(url))
        }
        if !links.isEmpty { groups.append(Group(title: "Support links", entries: links)) }
        if let station {
            var entries: [Entry] = []
            if let url = station.websiteURL, let host = url.host {
                entries.append(Entry(title: "Website: \(host)", action: .open(url)))
            }
            entries.append(Entry(title: "Copy Stream URL", action: .copy(station.streamURL.absoluteString)))
            entries.append(Entry(title: "Edit Station", action: .editStation))
            groups.append(Group(title: "Station: \(station.name)", entries: entries))
        }
        return groups
    }

    public static func isActive(nowPlaying: NowPlaying?, station: StationInfo?,
                                song: TrackActions.Song? = nil, supportLinks: [RelaySupportLink] = []) -> Bool {
        !groups(nowPlaying: nowPlaying, station: station, song: song, supportLinks: supportLinks).isEmpty
    }
}
