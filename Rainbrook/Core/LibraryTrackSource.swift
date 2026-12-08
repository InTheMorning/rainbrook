import Foundation

/// ADR 0044 item 15: the data of a row that the tap of "Not in Library" adds.
public enum LibraryAddTarget: Sendable {
    case release(LibraryRelease)
    case tracks([LibraryTrack])
    case releaseFeed(feedGuid: String)
    case track(feedGuid: String, trackGuid: String)
}

public enum LibraryAddItems: Equatable, Sendable {
    case release(LibraryRelease)
    case tracks([LibraryTrack])
}

public enum LibraryAddError: Error, Equatable, Sendable { case unplayableRelease, unresolvedTrack }

/// ADR 0044 item 45, step 3: the release data for playlist tracks. ADR 0044 item 15: the items of an add from a row.
public enum LibraryTrackSource {
    public static func items(
        for target: LibraryAddTarget, client: MusicIndexClient, now: Double
    ) async throws -> LibraryAddItems {
        switch target {
        case .release(let release): return .release(release)
        case .tracks(let tracks): return .tracks(tracks)
        case .releaseFeed(let guid):
            let context = try await BrowserContext.load(kind: .album, feedGuid: guid, client: client, now: now)
            guard let release = LibraryRelease(feedGuid: guid, context: context) else {
                throw LibraryAddError.unplayableRelease
            }
            return .release(release)
        case .track(let feedGuid, let trackGuid):
            let feed: FeedResponse = try await client.object(.feed(guid: feedGuid), now: now)
            let track: TrackResponse = try await client.object(.track(feedGuid: feedGuid, trackGuid: trackGuid), now: now)
            guard let item = BrowserContext.queueItem(track) else { throw LibraryAddError.unresolvedTrack }
            return .tracks([LibraryTrack(item: item, release: BrowserContext.Release(feed: feed))])
        }
    }

    public static func tracks(
        for items: [QueueItem], client: MusicIndexClient, now: Double
    ) async throws -> [LibraryTrack] {
        var releases: [String: BrowserContext.Release] = [:]
        var tracks: [LibraryTrack] = []
        for item in items {
            let release: BrowserContext.Release
            if let existing = releases[item.feedGuid] {
                release = existing
            } else {
                let feed: FeedResponse = try await client.object(.feed(guid: item.feedGuid), now: now)
                release = BrowserContext.Release(feed: feed)
                releases[item.feedGuid] = release
            }
            tracks.append(LibraryTrack(item: item, release: release))
        }
        return tracks
    }
}
