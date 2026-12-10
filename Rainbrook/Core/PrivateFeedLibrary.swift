import Foundation
import MusicIndexFFI

public enum LibrarySource: Codable, Hashable, Sendable {
    case index
    case privateFeed(PrivateFeedSource)
}

public enum PrivateFeedFetchResult: String, Codable, Hashable, Sendable {
    case added, changed, notModified, failed
}

public struct PrivateFeedSource: Codable, Hashable, Sendable {
    public var url: String
    public var etag: String?
    public var lastModified: String?
    public var lastFetch: Date?
    public var lastResult: PrivateFeedFetchResult?

    public init(url: String, etag: String? = nil, lastModified: String? = nil,
                lastFetch: Date? = nil, lastResult: PrivateFeedFetchResult? = nil) {
        self.url = url
        self.etag = etag
        self.lastModified = lastModified
        self.lastFetch = lastFetch
        self.lastResult = lastResult
    }
}

public struct StoredPrivateFeedRecipient: Codable, Hashable, Sendable {
    public var name: String?
    public var routeType: String
    public var address: String
    public var customKey: String?
    public var customValue: String?
    public var split: String?
    public var fee: Bool

    public init(_ recipient: PrivateFeedRecipient) {
        name = recipient.name
        routeType = recipient.routeType
        address = recipient.address
        customKey = recipient.customKey
        customValue = recipient.customValue
        split = recipient.split
        fee = recipient.fee
    }
}

public struct StoredPrivateFeedValueBlock: Codable, Hashable, Sendable {
    public var valueType: String
    public var method: String?
    public var recipients: [StoredPrivateFeedRecipient]

    public init(_ block: PrivateFeedValueBlock) {
        valueType = block.valueType
        method = block.method
        recipients = block.recipients.map(StoredPrivateFeedRecipient.init)
    }
}

extension LibrarySource {
    public var isPrivate: Bool {
        if case .privateFeed = self { return true }
        return false
    }
}

extension LibraryTrack {
    public var isPrivate: Bool { librarySource?.isPrivate == true }
    public var isPrivateShow: Bool { isPrivate && medium != "music" && medium != "musicL" }

    /// ADR 0045 item 7: only the published GUIDs enter the play.
    public func valuePlay(playID: UUID) -> RelayTrackPlay? {
        guard isPrivate else { return nil }
        let itemBlocks = storedValueBlocks ?? []
        let blocks = itemBlocks.isEmpty ? storedChannelValueBlocks ?? [] : itemBlocks
        let destinations = blocks.filter { $0.valueType == "lightning" }.flatMap(\.recipients).compactMap { recipient in
            payableDestination(route: RelayRoute(
                kind: recipient.routeType, address: recipient.address, name: recipient.name,
                split: recipient.split.flatMap(Double.init), fee: recipient.fee,
                customKey: recipient.customKey, customValue: recipient.customValue
            ))
        }
        return RelayTrackPlay(title: title, feedGuid: podcastGuid ?? "", itemGuid: itemGuid ?? "",
                              feedTitle: releaseTitle, playId: playID.uuidString, destinations: destinations)
    }

    /// ADR 0045 item 7: the boost record has no field for a missing published GUID.
    public func valuePayload(playID: UUID) -> RelayValuePayload? {
        guard let play = valuePlay(playID: playID), var payload = onDemandPayload(play: play) else { return nil }
        if payload.feedGuid == "" { payload.feedGuid = nil }
        if payload.itemGuid == "" { payload.itemGuid = nil }
        return payload
    }
}

extension LibraryRelease {
    public var isPrivate: Bool { librarySource?.isPrivate == true }

    public init(privateFeed feed: PrivateFeed, source: PrivateFeedSource, makeKey: () -> UUID = UUID.init) {
        self = PrivateFeedLibrary.release(feed: feed, source: source, key: "private:" + makeKey().uuidString,
                                          previous: [], downloaded: [], makeKey: makeKey)
    }

    public func applying(_ outcome: PrivateFeedFetchOutcome, downloadedTrackKeys: Set<String>,
                         makeKey: () -> UUID = UUID.init) -> LibraryRelease {
        guard isPrivate, !outcome.skipped else { return self }
        if let feed = outcome.feed {
            return refreshed(privateFeed: feed, source: outcome.source,
                             downloadedTrackKeys: downloadedTrackKeys, makeKey: makeKey)
        }
        var kept = self
        kept.librarySource = .privateFeed(outcome.source)
        for index in kept.tracks.indices { kept.tracks[index].librarySource = kept.librarySource }
        return kept
    }

    public func refreshed(privateFeed feed: PrivateFeed, source: PrivateFeedSource,
                          downloadedTrackKeys: Set<String>, makeKey: () -> UUID = UUID.init) -> LibraryRelease {
        guard isPrivate else { return self }
        return PrivateFeedLibrary.release(feed: feed, source: source, key: feedGuid,
                                           previous: tracks, downloaded: downloadedTrackKeys, makeKey: makeKey)
    }
}

public enum PrivateFeedLibrary {
    static func release(feed: PrivateFeed, source: PrivateFeedSource, key: String,
                        previous: [LibraryTrack], downloaded: Set<String>, makeKey: () -> UUID) -> LibraryRelease {
        let title = feed.title ?? "Untitled feed"
        let word = releaseTypeWord(medium: feed.medium, releaseKind: nil, trackCount: Int64(feed.items.count)) ?? ""
        let blocks = feed.valueBlocks.map(StoredPrivateFeedValueBlock.init)
        // musicindex ADR 0124 R-PRIVATE-4 item 3: an episode of a show has the item word, for example "Episode".
        let music = feed.medium == "music" || feed.medium == "musicL"
        let trackWord = music ? word : itemTypeWord(medium: feed.medium)
        var remaining = previous
        var tracks = feed.items.compactMap { item -> LibraryTrack? in
            guard let audioURL = URL(string: item.enclosure.url) else { return nil }
            let match = item.guid ?? item.enclosure.url
            let old = remaining.firstIndex { $0.match == match }.map { remaining.remove(at: $0) }
            var track = LibraryTrack(
                feedGuid: key, trackGuid: old?.trackGuid ?? "private:" + makeKey().uuidString,
                title: item.title ?? "", artist: item.author ?? "", releaseTitle: title, typeWord: trackWord,
                releaseDate: item.pubDate.map { Date(timeIntervalSince1970: Double($0)) },
                durationSeconds: item.durationSecs.flatMap(Int.init(exactly:)),
                artworkURL: item.imageUrl.flatMap(URL.init(string:)), audioURL: audioURL,
                trackCount: feed.items.count, source: .privateFeed(source), medium: feed.medium,
                podcastGuid: feed.feedGuid, valueBlocks: item.valueBlocks.map(StoredPrivateFeedValueBlock.init)
            )
            track.match = match
            track.itemGuid = item.guid
            track.storedChannelValueBlocks = blocks
            return track
        }
        tracks += remaining.filter { downloaded.contains($0.trackGuid) }.map { old in
            var track = old
            track.librarySource = .privateFeed(source)
            track.storedChannelValueBlocks = blocks
            return track
        }
        return LibraryRelease(feedGuid: key, title: title, artist: feed.author ?? "", typeWord: word,
                              artworkURL: feed.imageUrl.flatMap(URL.init(string:)), tracks: tracks,
                              trackCount: feed.items.count, source: .privateFeed(source), medium: feed.medium,
                              podcastGuid: feed.feedGuid, valueBlocks: blocks)
    }
}
